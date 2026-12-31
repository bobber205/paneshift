import AppKit
import Metal
import MetalKit
import os
import simd

private let overlayLog = Logger(subsystem: "local.alexwait.PaneShift", category: "group-overlay")

struct GroupOverlayScene: Equatable {
    var rects: [CGRect] = []
    var smoothK: Float = 20.0
    var alpha: Float = 0.0
    var emphasis: Float = 0.0
    /// Optional landing-frame ghost preview during `⇧`-drag fusion.
    var proposedGhostRect: CGRect?
    var proposedGhostAlpha: Float = 0.0
    /// Optional highlighted shared seam bar during divider hover or drag.
    var activeSeamRect: CGRect?
    var activeSeamAlpha: Float = 0.0

    var isEmpty: Bool {
        alpha <= 0.004 && proposedGhostAlpha <= 0.004 && activeSeamAlpha <= 0.004
    }
}

/// Click-through per-screen Metal SDF overlay that renders:
/// 1. Warm golden metaball bridge during `⇧`-drag fusion
/// 2. Crisp 350 ms golden weld pulse on drop / keyboard group link (fades to 0% at rest)
/// 3. Subtle seam + group perimeter illumination when hovering or dragging a shared divider
@MainActor
final class GroupOverlayCoordinator {
    private var windows: [CGDirectDisplayID: GroupOverlayWindow] = [:]
    private var pulseTimer: Timer?
    private var pulseRects: [CGRect] = []
    private var pulseStart: CFAbsoluteTime = 0
    private var pulseDuration: CFTimeInterval = 0.38

    init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screensChanged() {
        rebuildWindows()
    }

    func render(scene: GroupOverlayScene) {
        pulseTimer?.invalidate()
        pulseTimer = nil
        if scene.isEmpty {
            hideAll()
            return
        }
        rebuildWindows()
        for win in windows.values {
            win.render(scene: scene)
        }
    }

    /// Fires a crisp ~380 ms golden weld pulse around `rects` and fades smoothly back to 0% at rest.
    func playWeldPulse(rects: [CGRect]) {
        guard !rects.isEmpty else { return }
        rebuildWindows()
        pulseRects = Array(rects.prefix(maxOverlayRects))
        pulseStart = CFAbsoluteTimeGetCurrent()
        pulseDuration = 0.42

        pulseTimer?.invalidate()
        pulseTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepWeldPulse()
            }
        }
        stepWeldPulse()
    }

    func clear() {
        pulseTimer?.invalidate()
        pulseTimer = nil
        hideAll()
    }

    private func stepWeldPulse() {
        let elapsed = CFAbsoluteTimeGetCurrent() - pulseStart
        if elapsed >= pulseDuration {
            clear()
            return
        }
        let t = Float(elapsed / pulseDuration)
        // Quick rise (first 18%), smooth cubic fade to 0%
        let alpha: Float
        let emphasis: Float
        if t < 0.18 {
            let u = t / 0.18
            alpha = 1.0 - pow(1.0 - u, 3.0)
            emphasis = u
        } else {
            let u = (t - 0.18) / 0.82
            alpha = max(0, pow(1.0 - u, 2.2))
            emphasis = max(0, 1.0 - u * 1.4)
        }

        let scene = GroupOverlayScene(
            rects: pulseRects,
            smoothK: 22.0 + 8.0 * emphasis,
            alpha: alpha,
            emphasis: emphasis
        )
        for win in windows.values {
            win.render(scene: scene)
        }
    }

    private func hideAll() {
        for win in windows.values {
            win.hideIfNeeded()
        }
    }

    private func rebuildWindows() {
        let screens = NSScreen.screens
        let primaryHeight = screens.first?.frame.height ?? 0
        var activeIDs = Set<CGDirectDisplayID>()

        for screen in screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
                continue
            }
            activeIDs.insert(id)
            let quartzOrigin = CGPoint(x: screen.frame.minX, y: primaryHeight - screen.frame.maxY)
            if let existing = windows[id] {
                existing.update(frame: screen.frame, quartzOrigin: quartzOrigin)
            } else {
                windows[id] = GroupOverlayWindow(screen: screen, quartzOrigin: quartzOrigin)
            }
        }

        for (id, win) in windows where !activeIDs.contains(id) {
            win.close()
            windows.removeValue(forKey: id)
        }
    }
}

// MARK: - Per-Screen Metal Window

private let maxOverlayRects = 8

private struct OverlayGPURect {
    var center: SIMD2<Float>
    var halfSize: SIMD2<Float>
}

private struct OverlayGPUUniforms {
    var backingScale: Float
    var rectCount: Int32
    var alpha: Float
    var smoothK: Float
    var emphasis: Float
    var borderPad: Float
    var cornerRadius: Float
    var ghostAlpha: Float
    var ghostCenter: SIMD2<Float>
    var ghostHalfSize: SIMD2<Float>
    var seamCenter: SIMD2<Float>
    var seamHalfSize: SIMD2<Float>
    var seamAlpha: Float
    var _pad: Float
}

@MainActor
private final class GroupOverlayWindow: NSWindow, MTKViewDelegate {
    private var quartzOrigin: CGPoint
    private let metalView: MTKView
    private var commandQueue: MTLCommandQueue?
    private var pipelineState: MTLRenderPipelineState?

    private var localRects: [CGRect] = []
    private var localGhost: CGRect?
    private var localSeam: CGRect?
    private var scene = GroupOverlayScene()

    init(screen: NSScreen, quartzOrigin: CGPoint) {
        self.quartzOrigin = quartzOrigin
        let device = MTLCreateSystemDefaultDevice()
        self.metalView = MTKView(frame: CGRect(origin: .zero, size: screen.frame.size), device: device)

        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        isReleasedWhenClosed = false

        metalView.wantsLayer = true
        metalView.layer?.isOpaque = false
        (metalView.layer as? CAMetalLayer)?.isOpaque = false
        metalView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        metalView.colorPixelFormat = .bgra8Unorm
        metalView.framebufferOnly = true
        metalView.enableSetNeedsDisplay = false
        metalView.isPaused = true
        metalView.delegate = self
        metalView.autoresizingMask = [.width, .height]
        contentView = metalView

        if let device {
            setupMetal(device: device)
        }
    }

    func update(frame: CGRect, quartzOrigin: CGPoint) {
        self.quartzOrigin = quartzOrigin
        setFrame(frame, display: false)
        metalView.frame = CGRect(origin: .zero, size: frame.size)
    }

    func render(scene: GroupOverlayScene) {
        let localBounds = CGRect(origin: .zero, size: frame.size)
        let mappedRects = scene.rects.compactMap { toLocal($0, inside: localBounds) }
        let mappedGhost = scene.proposedGhostRect.flatMap { toLocal($0, inside: localBounds) }
        let mappedSeam = scene.activeSeamRect.flatMap { toLocal($0, inside: localBounds) }

        if mappedRects.isEmpty && mappedGhost == nil && mappedSeam == nil {
            hideIfNeeded()
            return
        }

        self.scene = scene
        self.localRects = mappedRects
        self.localGhost = mappedGhost
        self.localSeam = mappedSeam

        if !isVisible {
            orderFrontRegardless()
        }
        metalView.draw()
    }

    func hideIfNeeded() {
        localRects = []
        localGhost = nil
        localSeam = nil
        if isVisible {
            orderOut(nil)
        }
    }

    private func toLocal(_ quartzRect: CGRect, inside localBounds: CGRect) -> CGRect? {
        let local = CGRect(
            x: quartzRect.minX - quartzOrigin.x,
            y: quartzRect.minY - quartzOrigin.y,
            width: quartzRect.width,
            height: quartzRect.height
        )
        return local.insetBy(dx: -56, dy: -56).intersects(localBounds) ? local : nil
    }

    private func setupMetal(device: MTLDevice) {
        commandQueue = device.makeCommandQueue()
        do {
            let library = try device.makeLibrary(source: Self.shaderSource, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name: "groupOverlayVertex")
            desc.fragmentFunction = library.makeFunction(name: "groupOverlayFragment")
            desc.colorAttachments[0].pixelFormat = metalView.colorPixelFormat
            desc.colorAttachments[0].isBlendingEnabled = true
            desc.colorAttachments[0].rgbBlendOperation = .add
            desc.colorAttachments[0].alphaBlendOperation = .add
            desc.colorAttachments[0].sourceRGBBlendFactor = .one
            desc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            desc.colorAttachments[0].sourceAlphaBlendFactor = .one
            desc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
            pipelineState = try device.makeRenderPipelineState(descriptor: desc)
        } catch {
            overlayLog.error("GroupOverlay shader compile failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let pipelineState,
              let commandQueue,
              let descriptor = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor)
        else { return }

        var gpuRects: [OverlayGPURect] = localRects.prefix(maxOverlayRects).map { r in
            OverlayGPURect(
                center: SIMD2<Float>(Float(r.midX), Float(r.midY)),
                halfSize: SIMD2<Float>(Float(r.width * 0.5), Float(r.height * 0.5))
            )
        }
        let count = Int32(gpuRects.count)
        while gpuRects.count < maxOverlayRects {
            gpuRects.append(OverlayGPURect(center: .zero, halfSize: .zero))
        }

        let ghostCenter = localGhost.map { SIMD2<Float>(Float($0.midX), Float($0.midY)) } ?? .zero
        let ghostHalf = localGhost.map { SIMD2<Float>(Float($0.width * 0.5), Float($0.height * 0.5)) } ?? .zero
        let seamCenter = localSeam.map { SIMD2<Float>(Float($0.midX), Float($0.midY)) } ?? .zero
        let seamHalf = localSeam.map { SIMD2<Float>(Float(max(2, $0.width * 0.5)), Float(max(2, $0.height * 0.5))) } ?? .zero

        let scale = Float(view.drawableSize.width / max(1, view.bounds.width))
        var uniforms = OverlayGPUUniforms(
            backingScale: max(1, scale),
            rectCount: count,
            alpha: scene.alpha,
            smoothK: scene.smoothK,
            emphasis: scene.emphasis,
            borderPad: 7.0,
            cornerRadius: 11.5,
            ghostAlpha: localGhost != nil ? scene.proposedGhostAlpha : 0,
            ghostCenter: ghostCenter,
            ghostHalfSize: ghostHalf,
            seamCenter: seamCenter,
            seamHalfSize: seamHalf,
            seamAlpha: localSeam != nil ? scene.activeSeamAlpha : 0,
            _pad: 0
        )

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<OverlayGPUUniforms>.stride, index: 0)
        encoder.setFragmentBytes(&gpuRects, length: MemoryLayout<OverlayGPURect>.stride * maxOverlayRects, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct GPURect {
        float2 center;
        float2 halfSize;
    };

    struct Uniforms {
        float backingScale;
        int rectCount;
        float alpha;
        float smoothK;
        float emphasis;
        float borderPad;
        float cornerRadius;
        float ghostAlpha;
        float2 ghostCenter;
        float2 ghostHalfSize;
        float2 seamCenter;
        float2 seamHalfSize;
        float seamAlpha;
        float _pad;
    };

    struct VertexOut {
        float4 position [[position]];
    };

    vertex VertexOut groupOverlayVertex(uint vid [[vertex_id]]) {
        float2 pos[3] = {
            float2(-1.0, -1.0),
            float2( 3.0, -1.0),
            float2(-1.0,  3.0)
        };
        VertexOut out;
        out.position = float4(pos[vid], 0.0, 1.0);
        return out;
    }

    inline float sdRoundedBox(float2 p, float2 b, float r) {
        float cr = min(r, min(b.x, b.y));
        float2 q = abs(p) - b + cr;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - cr;
    }

    inline float smin(float a, float b, float k) {
        if (k <= 0.001) return min(a, b);
        float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
        return mix(b, a, h) - k * h * (1.0 - h);
    }

    fragment float4 groupOverlayFragment(
        VertexOut in [[stage_in]],
        constant Uniforms &u [[buffer(0)]],
        constant GPURect *rects [[buffer(1)]]
    ) {
        float2 p = in.position.xy / u.backingScale;
        float4 accum = float4(0.0);

        // Warm golden-amber liquid glass palette (#FFB84D -> #FF8A00)
        float3 warmCore = float3(1.00, 0.75, 0.42);
        float3 warmRim  = float3(1.00, 0.92, 0.76);
        float3 warmHalo = float3(1.00, 0.56, 0.14);

        if (u.rectCount > 0 && u.alpha > 0.004) {
            float dOuter = 1e6;
            float dInner = 1e6;
            for (int i = 0; i < u.rectCount; ++i) {
                float2 padHalf = rects[i].halfSize + float2(u.borderPad);
                float dPad = sdRoundedBox(p - rects[i].center, padHalf, u.cornerRadius + u.borderPad * 0.6);
                dOuter = (i == 0) ? dPad : smin(dOuter, dPad, u.smoothK);

                float dIn = sdRoundedBox(p - rects[i].center, rects[i].halfSize, u.cornerRadius);
                dInner = min(dInner, dIn);
            }

            float outsideCutout = smoothstep(-0.5, 0.9, dInner);
            float outerShell = (1.0 - smoothstep(-0.75, 0.85, dOuter)) * outsideCutout;
            float outerRim = exp(-pow(dOuter / 1.15, 2.0)) * outsideCutout;
            float halo = exp(-max(dOuter, 0.0) * 0.13) * smoothstep(-1.0, 1.5, dOuter) * outsideCutout;

            // Subtle inward rim so screen-edge / 0-gap windows always show crisp golden framing
            float insideEdgeDist = max(-dInner, 0.0);
            float insideMask = 1.0 - smoothstep(-0.5, 0.75, dInner);
            float innerRim = exp(-pow((insideEdgeDist - 1.1) / 1.45, 2.0)) * insideMask;

            float boost = 1.0 + u.emphasis * 0.30;
            float shellA = outerShell * (0.52 + u.emphasis * 0.14);
            float rimA = clamp((outerRim * 0.90 + innerRim * 0.78) * boost, 0.0, 1.0);
            float haloA = halo * (0.28 + u.emphasis * 0.12);

            float a = clamp(shellA + rimA * 0.74 + haloA, 0.0, 0.95) * u.alpha;
            float3 rgb = (warmCore * shellA + warmRim * rimA + warmHalo * haloA) * u.alpha;
            rgb = min(rgb, float3(a));

            accum = float4(rgb, a);
        }

        // Destination ghost preview during Shift-drag fusion
        if (u.ghostAlpha > 0.004 && u.ghostHalfSize.x > 10.0) {
            float dGhost = sdRoundedBox(p - u.ghostCenter, u.ghostHalfSize, u.cornerRadius);
            float outline = exp(-pow(dGhost / 1.4, 2.0));
            float fill = (1.0 - smoothstep(-0.75, 0.75, dGhost)) * 0.10;
            float ga = clamp((outline * 0.78 + fill) * u.ghostAlpha, 0.0, 0.88);
            float3 gcol = mix(warmCore, warmRim, outline) * ga;
            accum.rgb = gcol + accum.rgb * (1.0 - ga);
            accum.a   = ga   + accum.a   * (1.0 - ga);
        }

        // Illuminated pill handle along the active hovered/dragged interior seam
        if (u.seamAlpha > 0.004 && u.seamHalfSize.x > 0.5) {
            float dSeam = sdRoundedBox(p - u.seamCenter, u.seamHalfSize, min(u.seamHalfSize.x, u.seamHalfSize.y));
            float bar = 1.0 - smoothstep(-0.6, 0.9, dSeam);
            float glow = exp(-max(dSeam, 0.0) * 0.25) * 0.45;
            float sa = clamp((bar * 0.92 + glow) * u.seamAlpha, 0.0, 0.96);
            float3 scol = mix(warmCore, warmRim, bar) * sa;
            accum.rgb = scol + accum.rgb * (1.0 - sa);
            accum.a   = sa   + accum.a   * (1.0 - sa);
        }

        return accum;
    }
    """
}
