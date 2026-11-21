// Public iOS ABI declarations used only for the Linux cross-build.
// The native GitHub Actions build uses Apple's SDK headers instead.
#pragma once
#include <stddef.h>

typedef signed char BOOL;
typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef double CGFloat;
typedef struct { CGFloat x, y; } CGPoint;
typedef struct { CGFloat width, height; } CGSize;
typedef struct { CGPoint origin; CGSize size; } CGRect;
typedef double NSTimeInterval;
typedef NSUInteger NSStringCompareOptions;
typedef NSUInteger NSSearchPathDirectory;
typedef NSUInteger NSSearchPathDomainMask;
typedef NSUInteger NSFileManagerItemReplacementOptions;
typedef NSUInteger NSURLRequestCachePolicy;
typedef NSUInteger NSJSONReadingOptions;
typedef NSInteger NSByteCountFormatterCountStyle;
typedef struct { NSUInteger location; NSUInteger length; } NSRange;

#define nil ((id)0)
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define NSNotFound 0x7fffffffffffffffL
enum {
    NSRegularExpressionSearch = 1024,
    NSUTF8StringEncoding = 4,
    NSDocumentDirectory = 9,
    NSUserDomainMask = 1,
    NSURLRequestReloadIgnoringLocalCacheData = 1,
    NSByteCountFormatterCountStyleFile = 0
};

@class NSString, NSArray, NSDictionary, NSError, NSURL, NSURLRequest, NSURLResponse;
@class NSURLSessionDataTask, NSURLSessionDownloadTask, NSCharacterSet, NSData;

__attribute__((objc_root_class))
@interface NSObject
+ (instancetype)alloc;
+ (instancetype)new;
+ (Class)class;
- (instancetype)init;
- (BOOL)isKindOfClass:(Class)classObject;
@end

@interface NSString : NSObject
@property (readonly) NSUInteger length;
@property (readonly) NSString *lowercaseString;
- (instancetype)initWithData:(NSData *)data encoding:(NSUInteger)encoding;
- (NSString *)stringByAppendingString:(NSString *)string;
+ (instancetype)stringWithFormat:(NSString *)format, ...;
- (BOOL)isEqualToString:(NSString *)string;
- (NSRange)rangeOfString:(NSString *)string options:(NSStringCompareOptions)options;
- (NSString *)stringByTrimmingCharactersInSet:(NSCharacterSet *)set;
@end

@interface NSMutableString : NSString
+ (instancetype)string;
- (void)appendFormat:(NSString *)format, ...;
@end

@interface NSArray<__covariant ObjectType> : NSObject
@property (readonly) ObjectType firstObject;
+ (instancetype)arrayWithObjects:(const id [])objects count:(NSUInteger)count;
@end

@interface NSDictionary<KeyType, __covariant ObjectType> : NSObject
+ (instancetype)dictionaryWithObjects:(const id [])objects forKeys:(const id [])keys count:(NSUInteger)count;
- (ObjectType)objectForKeyedSubscript:(KeyType)key;
- (unsigned long long)fileSize;
@end

@interface NSNumber : NSObject
+ (NSNumber *)numberWithBool:(BOOL)value;
+ (NSNumber *)numberWithChar:(signed char)value;
+ (NSNumber *)numberWithInt:(int)value;
- (BOOL)boolValue;
- (long long)longLongValue;
- (double)doubleValue;
@end

@interface NSCharacterSet : NSObject
@property (class, readonly) NSCharacterSet *whitespaceAndNewlineCharacterSet;
@end

@interface NSUserDefaults : NSObject
@property (class, readonly) NSUserDefaults *standardUserDefaults;
- (BOOL)boolForKey:(NSString *)key;
- (void)setBool:(BOOL)value forKey:(NSString *)key;
- (NSDictionary *)dictionaryForKey:(NSString *)key;
- (NSData *)dataForKey:(NSString *)key;
- (NSString *)stringForKey:(NSString *)key;
- (void)setObject:(id)value forKey:(NSString *)key;
- (void)removeObjectForKey:(NSString *)key;
@end

@interface NSURL : NSObject
+ (instancetype)URLWithString:(NSString *)string;
@property (readonly) NSString *scheme;
@property (readonly) NSString *host;
@property (readonly) NSString *user;
@property (readonly) NSString *password;
@property (readonly) NSString *path;
@property (readonly) NSString *query;
@property (readonly) NSString *fragment;
@property (readonly) NSString *absoluteString;
- (NSURL *)URLByAppendingPathComponent:(NSString *)component isDirectory:(BOOL)isDirectory;
@end

@interface NSURLRequest : NSObject
@property (readonly) NSURL *URL;
+ (instancetype)requestWithURL:(NSURL *)url cachePolicy:(NSURLRequestCachePolicy)cachePolicy timeoutInterval:(NSTimeInterval)seconds;
@end

@interface NSMutableURLRequest : NSURLRequest
@property (copy) NSString *HTTPMethod;
@property (copy) NSData *HTTPBody;
- (void)setValue:(NSString *)value forHTTPHeaderField:(NSString *)field;
@end

@interface NSURLResponse : NSObject
@property (readonly) NSURL *URL;
@end

@interface NSHTTPURLResponse : NSURLResponse
@property (readonly) NSInteger statusCode;
@end

@interface NSData : NSObject
- (NSString *)base64EncodedStringWithOptions:(NSUInteger)options;
@property (readonly) NSUInteger length;
@end

@interface NSJSONSerialization : NSObject
+ (NSData *)dataWithJSONObject:(id)object options:(NSUInteger)options error:(NSError **)error;
+ (id)JSONObjectWithData:(NSData *)data options:(NSJSONReadingOptions)options error:(NSError **)error;
@end

@interface NSURLSessionTask : NSObject
- (void)resume;
@end
@interface NSURLSessionDataTask : NSURLSessionTask
@end
@interface NSURLSessionDownloadTask : NSURLSessionTask
@end

@interface NSURLSession : NSObject
@property (class, readonly) NSURLSession *sharedSession;
- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)request completionHandler:(void (^)(NSData *, NSURLResponse *, NSError *))handler;
- (NSURLSessionDownloadTask *)downloadTaskWithURL:(NSURL *)url completionHandler:(void (^)(NSURL *, NSURLResponse *, NSError *))handler;
@end

@interface NSInputStream : NSObject
+ (instancetype)inputStreamWithURL:(NSURL *)url;
- (void)open;
- (void)close;
- (NSInteger)read:(unsigned char *)bytes maxLength:(NSUInteger)length;
@end

@interface NSByteCountFormatter : NSObject
+ (NSString *)stringFromByteCount:(long long)count countStyle:(NSByteCountFormatterCountStyle)style;
@end

@interface NSFileManager : NSObject
@property (class, readonly) NSFileManager *defaultManager;
- (NSArray<NSURL *> *)URLsForDirectory:(NSSearchPathDirectory)directory inDomains:(NSSearchPathDomainMask)domain;
- (BOOL)createDirectoryAtURL:(NSURL *)url withIntermediateDirectories:(BOOL)intermediates attributes:(NSDictionary *)attributes error:(NSError **)error;
- (NSDictionary *)attributesOfItemAtPath:(NSString *)path error:(NSError **)error;
- (BOOL)moveItemAtURL:(NSURL *)source toURL:(NSURL *)destination error:(NSError **)error;
- (BOOL)fileExistsAtPath:(NSString *)path;
- (BOOL)replaceItemAtURL:(NSURL *)original withItemAtURL:(NSURL *)replacement backupItemName:(NSString *)name options:(NSFileManagerItemReplacementOptions)options resultingItemURL:(NSURL **)result error:(NSError **)error;
@end

extern NSString *NSStringFromClass(Class cls);
typedef struct dispatch_queue_s *dispatch_queue_t;
extern struct dispatch_queue_s _dispatch_main_q;
static inline dispatch_queue_t dispatch_get_main_queue(void) { return &_dispatch_main_q; }
extern void dispatch_async(dispatch_queue_t queue, void (^work)(void));

typedef unsigned int CC_LONG;
typedef struct {
    CC_LONG count[2];
    CC_LONG hash[8];
    CC_LONG wbuf[16];
} CC_SHA256_CTX;
#define CC_SHA256_DIGEST_LENGTH 32
extern int CC_SHA256_Init(CC_SHA256_CTX *context);
extern int CC_SHA256_Update(CC_SHA256_CTX *context, const void *bytes, CC_LONG count);
extern int CC_SHA256_Final(unsigned char *digest, CC_SHA256_CTX *context);

typedef NSString *UIFontTextStyle;
typedef CGFloat UIFontWeight;
typedef NSInteger UIUserInterfaceStyle;
typedef NSInteger UILayoutConstraintAxis;
typedef NSUInteger UIControlEvents;
typedef NSInteger UIButtonConfigurationSize;
typedef NSInteger UIAlertControllerStyle;
typedef NSInteger UIAlertActionStyle;
typedef NSInteger UIKeyboardType;
typedef NSInteger UITextAutocapitalizationType;
typedef NSInteger UITextAutocorrectionType;
typedef NSInteger UIInterfaceOrientation;
typedef NSUInteger UIInterfaceOrientationMask;
typedef NSInteger UIViewContentMode;
typedef NSInteger UIStackViewDistribution;
typedef NSInteger UIStackViewAlignment;
typedef NSInteger UIScrollViewContentInsetAdjustmentBehavior;
typedef unsigned long long UIAccessibilityTraits;
typedef float UILayoutPriority;
enum {
    UIUserInterfaceStyleDark = 2,
    UILayoutConstraintAxisHorizontal = 0,
    UILayoutConstraintAxisVertical = 1,
    UIInterfaceOrientationLandscapeRight = 3,
    UIInterfaceOrientationMaskLandscape = (1 << 3) | (1 << 4),
    UIViewContentModeScaleAspectFit = 1,
    UIStackViewDistributionFillEqually = 1,
    UIStackViewAlignmentFill = 0,
    UIStackViewAlignmentCenter = 3,
    UIScrollViewContentInsetAdjustmentNever = 2,
    NSTextAlignmentCenter = 1,
    UIControlEventTouchUpInside = 1 << 6,
    UIButtonConfigurationSizeMedium = 2,
    UIAlertControllerStyleAlert = 1,
    UIAlertActionStyleDefault = 0,
    UIAlertActionStyleCancel = 1,
    UIKeyboardTypeURL = 3,
    UITextAutocapitalizationTypeNone = 0,
    UITextAutocorrectionTypeNo = 1
};

extern UIFontTextStyle const UIFontTextStyleFootnote, UIFontTextStyleSubheadline, UIFontTextStyleTitle2;
extern UIAccessibilityTraits const UIAccessibilityTraitHeader;
#define UILayoutPriorityDefaultLow ((UILayoutPriority)250)

@class UIView, UIViewController, NSLayoutConstraint, NSLayoutDimension, NSLayoutXAxisAnchor, NSLayoutYAxisAnchor;
@class UIButtonConfiguration, UIAction, UIAlertAction, UITextField, UIWindowScene;
@class UIPopoverPresentationController, UIImage;

@protocol UIApplicationDelegate
@end
@protocol UIWindowSceneDelegate
@end

@interface UIResponder : NSObject
@end

@interface UIColor : NSObject
@property (class, readonly) UIColor *blackColor;
@property (class, readonly) UIColor *whiteColor;
@property (class, readonly) UIColor *secondaryLabelColor;
+ (UIColor *)colorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha;
@end

@interface UIFont : NSObject
+ (UIFont *)preferredFontForTextStyle:(UIFontTextStyle)style;
+ (UIFont *)systemFontOfSize:(CGFloat)size weight:(UIFontWeight)weight;
@end

@interface NSLayoutAnchor<AnchorType> : NSObject
- (NSLayoutConstraint *)constraintEqualToAnchor:(NSLayoutAnchor<AnchorType> *)anchor;
- (NSLayoutConstraint *)constraintEqualToAnchor:(NSLayoutAnchor<AnchorType> *)anchor constant:(CGFloat)constant;
@end
@interface NSLayoutXAxisAnchor : NSLayoutAnchor<NSLayoutXAxisAnchor *>
@end
@interface NSLayoutYAxisAnchor : NSLayoutAnchor<NSLayoutYAxisAnchor *>
@end
@interface NSLayoutDimension : NSLayoutAnchor<NSLayoutDimension *>
- (NSLayoutConstraint *)constraintGreaterThanOrEqualToAnchor:(NSLayoutDimension *)anchor constant:(CGFloat)constant;
- (NSLayoutConstraint *)constraintEqualToAnchor:(NSLayoutDimension *)anchor multiplier:(CGFloat)multiplier;
- (NSLayoutConstraint *)constraintGreaterThanOrEqualToConstant:(CGFloat)constant;
@end
@interface NSLayoutConstraint : NSObject
@property (getter=isActive) BOOL active;
+ (void)activateConstraints:(NSArray<NSLayoutConstraint *> *)constraints;
@end

@interface UILayoutGuide : NSObject
@property (readonly) NSLayoutXAxisAnchor *centerXAnchor;
@property (readonly) NSLayoutYAxisAnchor *centerYAnchor;
@property (readonly) NSLayoutYAxisAnchor *topAnchor;
@property (readonly) NSLayoutYAxisAnchor *bottomAnchor;
@property (readonly) NSLayoutXAxisAnchor *leadingAnchor;
@property (readonly) NSLayoutXAxisAnchor *trailingAnchor;
@property (readonly) NSLayoutDimension *widthAnchor;
@property (readonly) NSLayoutDimension *heightAnchor;
@end

@interface CALayer : NSObject
@property CGFloat cornerRadius;
@end

@interface UIView : UIResponder
@property UIColor *backgroundColor;
@property UIColor *tintColor;
@property (readonly) CALayer *layer;
@property CGRect bounds;
@property UIViewContentMode contentMode;
@property BOOL clipsToBounds;
@property (getter=isHidden) BOOL hidden;
@property (getter=isOpaque) BOOL opaque;
@property BOOL isAccessibilityElement;
@property (copy) NSString *accessibilityLabel;
@property UIAccessibilityTraits accessibilityTraits;
@property BOOL translatesAutoresizingMaskIntoConstraints;
@property (readonly) UILayoutGuide *safeAreaLayoutGuide;
@property (readonly) NSLayoutXAxisAnchor *centerXAnchor;
@property (readonly) NSLayoutYAxisAnchor *centerYAnchor;
@property (readonly) NSLayoutYAxisAnchor *topAnchor;
@property (readonly) NSLayoutYAxisAnchor *bottomAnchor;
@property (readonly) NSLayoutXAxisAnchor *leadingAnchor;
@property (readonly) NSLayoutXAxisAnchor *trailingAnchor;
@property (readonly) NSLayoutDimension *widthAnchor;
@property (readonly) NSLayoutDimension *heightAnchor;
- (void)addSubview:(UIView *)view;
- (void)setContentHuggingPriority:(UILayoutPriority)priority forAxis:(UILayoutConstraintAxis)axis;
- (void)setContentCompressionResistancePriority:(UILayoutPriority)priority forAxis:(UILayoutConstraintAxis)axis;
@end

@interface UIImage : NSObject
+ (UIImage *)imageNamed:(NSString *)name;
+ (UIImage *)systemImageNamed:(NSString *)name;
@end

@interface UIImageView : UIView
- (instancetype)initWithImage:(UIImage *)image;
@end

@interface UIViewController : UIResponder
@property UIView *view;
@property UIUserInterfaceStyle overrideUserInterfaceStyle;
@property (readonly) UIPopoverPresentationController *popoverPresentationController;
@property (readonly) UIViewController *presentedViewController;
- (void)dismissViewControllerAnimated:(BOOL)animated completion:(void (^)(void))completion;
- (void)viewDidLoad;
- (void)viewDidLayoutSubviews;
- (void)presentViewController:(UIViewController *)controller animated:(BOOL)animated completion:(void (^)(void))completion;
@end

@interface UIScrollView : UIView
@property BOOL bounces;
@property UIScrollViewContentInsetAdjustmentBehavior contentInsetAdjustmentBehavior;
@property (readonly) UILayoutGuide *contentLayoutGuide;
@property (readonly) UILayoutGuide *frameLayoutGuide;
@end

@interface UIStackView : UIView
@property UILayoutConstraintAxis axis;
@property UIStackViewDistribution distribution;
@property UIStackViewAlignment alignment;
- (instancetype)initWithArrangedSubviews:(NSArray<UIView *> *)views;
@property CGFloat spacing;
- (void)addArrangedSubview:(UIView *)view;
- (void)setCustomSpacing:(CGFloat)spacing afterView:(UIView *)view;
@end

@interface UILabel : UIView
@property NSInteger textAlignment;
@property (copy) NSString *text;
@property UIColor *textColor;
@property UIFont *font;
@property BOOL adjustsFontForContentSizeCategory;
@property NSInteger numberOfLines;
@end

@interface UIButton : UIView
@property (getter=isEnabled) BOOL enabled;
+ (instancetype)buttonWithConfiguration:(UIButtonConfiguration *)configuration primaryAction:(UIAction *)action;
- (void)addTarget:(id)target action:(SEL)action forControlEvents:(UIControlEvents)events;
@end

@interface UIButtonConfiguration : NSObject
@property (copy) NSString *title;
@property UIButtonConfigurationSize buttonSize;
@property UIImage *image;
@property CGFloat imagePadding;
@property UIColor *baseBackgroundColor;
@property UIColor *baseForegroundColor;
+ (instancetype)filledButtonConfiguration;
+ (instancetype)tintedButtonConfiguration;
@end

@interface UIAlertController : UIViewController
@property (readonly) NSArray<UITextField *> *textFields;
+ (instancetype)alertControllerWithTitle:(NSString *)title message:(NSString *)message preferredStyle:(UIAlertControllerStyle)style;
- (void)addAction:(UIAlertAction *)action;
- (void)addTextFieldWithConfigurationHandler:(void (^)(UITextField *))handler;
@end

@interface UIAlertAction : NSObject
+ (instancetype)actionWithTitle:(NSString *)title style:(UIAlertActionStyle)style handler:(void (^)(UIAlertAction *))handler;
@end

@interface UITextField : UIView
@property (copy) NSString *text;
@property (copy) NSString *placeholder;
@property UIKeyboardType keyboardType;
@property UITextAutocapitalizationType autocapitalizationType;
@property UITextAutocorrectionType autocorrectionType;
@end

@interface UIPasteboard : NSObject
@property (copy) NSString *string;
+ (UIPasteboard *)generalPasteboard;
@end

@interface UIActivityViewController : UIViewController
- (instancetype)initWithActivityItems:(NSArray *)items applicationActivities:(NSArray *)activities;
@end

@interface UIPopoverPresentationController : NSObject
@property UIView *sourceView;
@end

@interface UIScene : UIResponder
@end
@interface UIWindowScene : UIScene
@end
@interface UISceneSession : NSObject
@end
@interface UISceneConnectionOptions : NSObject
@end

@interface UIWindow : UIView
@property UIViewController *rootViewController;
- (instancetype)initWithWindowScene:(UIWindowScene *)scene;
- (void)makeKeyAndVisible;
@end

extern int UIApplicationMain(int argc, char *argv[], NSString *principal, NSString *delegate);

@interface WKFrameInfo : NSObject
@property (readonly, getter=isMainFrame) BOOL mainFrame;
@end
@interface WKScriptMessage : NSObject
@property (readonly) NSString *name;
@property (readonly) id body;
@property (readonly) WKFrameInfo *frameInfo;
@end
@class WKUserContentController;
@protocol WKScriptMessageHandler
- (void)userContentController:(WKUserContentController *)controller didReceiveScriptMessage:(WKScriptMessage *)message;
@end
@protocol WKNavigationDelegate
@end
@interface WKUserContentController : NSObject
- (void)addScriptMessageHandler:(id<WKScriptMessageHandler>)handler name:(NSString *)name;
@end
typedef NSUInteger WKAudiovisualMediaTypes;
enum { WKAudiovisualMediaTypeNone = 0 };
@interface WKWebViewConfiguration : NSObject
@property WKAudiovisualMediaTypes mediaTypesRequiringUserActionForPlayback;
@property WKUserContentController *userContentController;
@end
typedef NSInteger WKNavigationActionPolicy;
enum { WKNavigationActionPolicyCancel = 0, WKNavigationActionPolicyAllow = 1 };
@interface WKNavigationAction : NSObject
@property (readonly) NSURLRequest *request;
@end
@class WKNavigation;
@interface WKWebView : UIView
@property (weak) id<WKNavigationDelegate> navigationDelegate;
@property (readonly) UIScrollView *scrollView;
- (instancetype)initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration;
- (WKNavigation *)loadFileURL:(NSURL *)URL allowingReadAccessToURL:(NSURL *)readAccessURL;
- (void)evaluateJavaScript:(NSString *)script completionHandler:(void (^)(id, NSError *))completion;
@end

@interface NSUUID : NSObject
+ (instancetype)UUID;
@property (readonly) NSString *UUIDString;
@end

@interface NSBundle : NSObject
- (id)objectForInfoDictionaryKey:(NSString *)key;
@property (class, readonly) NSBundle *mainBundle;
@property (readonly) NSURL *resourceURL;
- (NSURL *)URLForResource:(NSString *)name withExtension:(NSString *)extension subdirectory:(NSString *)subpath;
@end
typedef NSInteger LAPolicy;
enum { LAPolicyDeviceOwnerAuthentication = 2 };
@interface LAContext : NSObject
- (BOOL)canEvaluatePolicy:(LAPolicy)policy error:(NSError **)error;
- (void)evaluatePolicy:(LAPolicy)policy localizedReason:(NSString *)reason reply:(void (^)(BOOL, NSError *))reply;
- (void)invalidate;
@end

@class NSProgress;
@interface NSItemProvider : NSObject
- (NSProgress *)loadDataRepresentationForTypeIdentifier:(NSString *)identifier completionHandler:(void (^)(NSData *, NSError *))completion;
@end
@interface PHPickerFilter : NSObject
@property (class, readonly) PHPickerFilter *imagesFilter;
@end
@interface PHPickerConfiguration : NSObject
@property NSInteger selectionLimit;
@property PHPickerFilter *filter;
@end
@interface PHPickerResult : NSObject
@property (readonly) NSItemProvider *itemProvider;
@end
@protocol PHPickerViewControllerDelegate
@end
@interface PHPickerViewController : UIViewController
@property (weak) id<PHPickerViewControllerDelegate> delegate;
- (instancetype)initWithConfiguration:(PHPickerConfiguration *)configuration;
@end

@interface SFSafariViewController : UIViewController
- (instancetype)initWithURL:(NSURL *)url;
@end

typedef const struct __CFData *CFDataRef;
typedef const struct __CFDictionary *CFDictionaryRef;
typedef const struct __CFString *CFStringRef;
typedef const struct __CFAllocator *CFAllocatorRef;
typedef const void *CFTypeRef;
typedef struct CGImage *CGImageRef;
typedef struct CGImageSource *CGImageSourceRef;
extern CFStringRef const kCGImageSourceCreateThumbnailFromImageAlways;
extern CFStringRef const kCGImageSourceCreateThumbnailWithTransform;
extern CFStringRef const kCGImageSourceThumbnailMaxPixelSize;
extern CGImageSourceRef CGImageSourceCreateWithData(CFDataRef data, CFDictionaryRef options);
extern CGImageRef CGImageSourceCreateThumbnailAtIndex(CGImageSourceRef source, size_t index, CFDictionaryRef options);
extern void CGImageRelease(CGImageRef image);
extern void CFRelease(CFTypeRef object);
extern NSData *UIImageJPEGRepresentation(UIImage *image, CGFloat quality);
@interface UIImage (ImageFromCoreGraphics)
+ (UIImage *)imageWithCGImage:(CGImageRef)image;
@end
