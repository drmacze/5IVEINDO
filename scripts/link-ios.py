"""Create link-only stubs for public symbols used by the Linux build."""
from pathlib import Path
import argparse

SYSTEM = """
dyld_stub_binder __NSConcreteStackBlock __Block_object_assign __Block_object_dispose
_CC_SHA256_Init _CC_SHA256_Update _CC_SHA256_Final _dispatch_async __dispatch_main_q
_memcpy _memset __Unwind_Resume ___stack_chk_guard ___stack_chk_fail
"""
OBJC = """
__objc_empty_cache _objc_msgSend _objc_msgSendSuper2
_objc_autoreleasePoolPush _objc_autoreleasePoolPop _objc_retain
_objc_release _objc_storeStrong _objc_storeWeak _objc_loadWeakRetained
_objc_initWeak _objc_copyWeak _objc_destroyWeak _objc_retainBlock
_objc_retainAutoreleasedReturnValue _objc_autoreleaseReturnValue
_objc_unsafeClaimAutoreleasedReturnValue _objc_retainAutoreleaseReturnValue
_objc_alloc _objc_alloc_init _objc_allocWithZone _objc_opt_class _objc_opt_isKindOfClass
_objc_opt_new _objc_opt_self _objc_setProperty_nonatomic_copy _objc_setProperty_nonatomic
_objc_claimAutoreleasedReturnValue
"""
FOUNDATION = """
___CFConstantStringClassReference _NSStringFromClass
"""
FOUNDATION_CLASSES = """
NSObject NSString NSMutableString NSArray NSDictionary NSCharacterSet
NSNumber NSBundle NSData NSUserDefaults NSUUID NSURL NSURLRequest NSMutableURLRequest NSHTTPURLResponse NSJSONSerialization NSURLSession
NSInputStream NSByteCountFormatter NSFileManager
"""
UIKIT = """
_UIApplicationMain _UIImageJPEGRepresentation _UIFontTextStyleFootnote
_UIFontTextStyleSubheadline _UIFontTextStyleTitle2
"""
UIKIT_CLASSES = """
UIResponder UIView UIViewController UIScrollView UIStackView UILabel UIColor UIButton UIImage UIImageView
UIButtonConfiguration UIFont NSLayoutConstraint UIAlertController
UIAlertAction UIPasteboard UIActivityViewController UIWindowScene UIWindow
"""


def write_stub(root, name, install_name, symbols, classes=""):
    path = root / name
    path.parent.mkdir(parents=True, exist_ok=True)
    lines = [
        "--- !tapi-tbd",
        "tbd-version: 4",
        "targets: [ arm64-ios ]",
        f"install-name: '{install_name}'",
        "current-version: 1.0",
        "exports:",
        "  - targets: [ arm64-ios ]",
        f"    symbols: [ {', '.join(symbols.split())} ]",
    ]
    if classes:
        lines.append(f"    objc-classes: [ {', '.join(classes.split())} ]")
    path.write_text("\n".join(lines + ["...", ""]), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    root = parser.parse_args().output
    write_stub(root, "lib/libSystem.tbd", "/usr/lib/libSystem.B.dylib", SYSTEM)
    write_stub(root, "lib/libobjc.tbd", "/usr/lib/libobjc.A.dylib", OBJC)
    for name, symbols, classes in (
        ("Foundation", FOUNDATION, FOUNDATION_CLASSES),
        ("UIKit", UIKIT, UIKIT_CLASSES),
        ("WebKit", "", "WKWebView WKWebViewConfiguration"),
        ("PhotosUI", "", "PHPickerConfiguration PHPickerFilter PHPickerViewController"),
        ("SafariServices", "", "SFSafariViewController"),
        ("LocalAuthentication", "", "LAContext"),
        ("ImageIO", "_CGImageSourceCreateWithData _CGImageSourceCreateThumbnailAtIndex "
         "_kCGImageSourceCreateThumbnailFromImageAlways _kCGImageSourceCreateThumbnailWithTransform "
         "_kCGImageSourceThumbnailMaxPixelSize", ""),
        ("CoreFoundation", "_CFRelease", ""),
        ("CoreGraphics", "_CGImageRelease", ""),
    ):
        framework = f"{name}.framework/{name}"
        write_stub(root, f"Frameworks/{framework}.tbd", f"/System/Library/Frameworks/{framework}", symbols, classes)


if __name__ == "__main__":
    main()
