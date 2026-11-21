import SwiftUI
import PhotosUI
import ImageIO

struct AtlasCommand: Equatable {
    let id = UUID()
    var action = ""
}

struct AtlasView: UIViewRepresentable {
    let command: AtlasCommand
    let image: UIImage?
    func makeUIView(context: Context) -> AtlasScroll { AtlasScroll() }
    func updateUIView(_ view: AtlasScroll, context: Context) { view.update(image, command: command) }
}

final class AtlasScroll: UIScrollView, UIScrollViewDelegate {
    private let raster = UIImageView()
    private let atlas = UIImage(named: "SanAndreas.jpg")
    private var accepted: UUID?
    private var lastSize = CGSize.zero
    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        contentInsetAdjustmentBehavior = .never
        backgroundColor = UIColor(red: 0.05, green: 0.65, blue: 0.80, alpha: 1)
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        raster.contentMode = .scaleToFill
        addSubview(raster)
        let tap = UITapGestureRecognizer(target: self, action: #selector(doubleTap(_:)))
        tap.numberOfTapsRequired = 2
        addGestureRecognizer(tap)
    }
    required init?(coder: NSCoder) { fatalError("Use init(frame:)") }
    func update(_ custom: UIImage?, command: AtlasCommand) {
        let image = custom ?? atlas
        if raster.image !== image {
            raster.image = image
            lastSize = .zero
            setNeedsLayout()
        }
        guard accepted != command.id else { return }
        accepted = command.id
        switch command.action {
        case "plus": adjust(zoomScale * 1.8)
        case "minus": adjust(zoomScale / 1.8)
        case "arrow.up.left.and.arrow.down.right": adjust(minimumZoomScale)
        default: break
        }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let size = raster.image?.size, size.width > 0, bounds.width > 0, bounds.height > 0 else { return }
        if bounds.size != lastSize {
            lastSize = bounds.size
            minimumZoomScale = min(1, bounds.width / size.width, bounds.height / size.height)
            maximumZoomScale = max(2, minimumZoomScale * 10)
            setZoomScale(1, animated:false)
            raster.frame = CGRect(origin:.zero,size:size)
            contentSize = size
            if raster.image === atlas {
                // Begin over the city streets. The overview button always fits the entire island.
                let cityScale = min(maximumZoomScale, max(minimumZoomScale, bounds.width / (size.width * 0.66)))
                let viewport = CGSize(width: bounds.width / cityScale, height: bounds.height / cityScale)
                let city = CGPoint(x: size.width * 0.51, y: size.height * 0.77)
                zoom(to: CGRect(x: city.x - viewport.width / 2, y: city.y - viewport.height / 2,
                                width: viewport.width, height: viewport.height), animated: false)
            } else {
                setZoomScale(minimumZoomScale, animated:false)
                centerMap()
                contentOffset = CGPoint(x:-contentInset.left,y:-contentInset.top)
            }
        }
    }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { raster }
    func scrollViewDidZoom(_ scrollView: UIScrollView) { centerMap() }
    private func centerMap() {
        let x = max(0,(bounds.width - contentSize.width)/2)
        let y = max(0,(bounds.height - contentSize.height)/2)
        contentInset = UIEdgeInsets(top:y,left:x,bottom:y,right:x)
    }
    private func adjust(_ scale: CGFloat, around point: CGPoint? = nil) {
        let target = max(minimumZoomScale,min(maximumZoomScale,scale))
        let center = point ?? convert(CGPoint(x:bounds.midX,y:bounds.midY),to:raster)
        let size = CGSize(width:bounds.width/target,height:bounds.height/target)
        zoom(to:CGRect(x:center.x-size.width/2,y:center.y-size.height/2,width:size.width,height:size.height),
             animated:!UIAccessibility.isReduceMotionEnabled)
    }
    @objc private func doubleTap(_ tap: UITapGestureRecognizer) {
        let next = zoomScale >= maximumZoomScale*0.9 ? minimumZoomScale : zoomScale*2.5
        adjust(next,around:tap.location(in:raster))
    }
}

struct MapPicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration:config)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ vc: PHPickerViewController, context: Context) {}
    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let owner: MapPicker
        init(_ owner: MapPicker) { self.owner = owner }
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            owner.dismiss()
            guard let provider = results.first?.itemProvider else { return }
            provider.loadFileRepresentation(forTypeIdentifier:"public.image") { url, _ in
                guard let url, let source = CGImageSourceCreateWithURL(url as CFURL,nil),
                      let thumb = CGImageSourceCreateThumbnailAtIndex(source,0,[
                        kCGImageSourceCreateThumbnailFromImageAlways:true,
                        kCGImageSourceCreateThumbnailWithTransform:true,
                        kCGImageSourceThumbnailMaxPixelSize:4096] as CFDictionary) else { return }
                DispatchQueue.main.async { self.owner.image = UIImage(cgImage:thumb) }
            }
        }
    }
}
