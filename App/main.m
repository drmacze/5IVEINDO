#ifdef FIVEINDO_CROSS_BUILD
#import "iOSInterfaces.h"
#else
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <PhotosUI/PhotosUI.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <SafariServices/SafariServices.h>
#import <ImageIO/ImageIO.h>
#import <CommonCrypto/CommonDigest.h>
#endif

static NSString *const ServerAddress = @"id-jkt01.altare.global:25982";
static NSString *const ManifestKey = @"rpManifestURL";
static const long long MaxPackageSize = 512LL * 1024 * 1024;

static NSURL *HTTPSURL(id value) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    NSURL *url = [NSURL URLWithString:value];
    return [url.scheme.lowercaseString isEqualToString:@"https"] &&
        url.host.length && !url.user.length && !url.password.length ? url : nil;
}

static BOOL Matches(NSString *text, NSString *pattern) {
    return [text rangeOfString:pattern options:NSRegularExpressionSearch].location != NSNotFound;
}

static NSString *FileHash(NSURL *url) {
    if (!url) return nil;
    NSInputStream *stream = [NSInputStream inputStreamWithURL:url];
    if (!stream) return nil;
    [stream open];
    CC_SHA256_CTX context;
    CC_SHA256_Init(&context);
    unsigned char buffer[32768];
    NSInteger count;
    while ((count = [stream read:buffer maxLength:sizeof(buffer)]) > 0) {
        CC_SHA256_Update(&context, buffer, (CC_LONG)count);
    }
    [stream close];
    if (count < 0) return nil;

    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_Final(digest, &context);
    NSMutableString *hex = [NSMutableString string];
    for (NSUInteger i = 0; i < sizeof(digest); i++) {
        [hex appendFormat:@"%02x", (unsigned int)digest[i]];
    }
    return hex;
}

@interface Package : NSObject
@property (nonatomic, copy) NSString *version;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *digest;
@property (nonatomic, strong) NSURL *url;
@property (nonatomic) long long size;
+ (instancetype)fromJSON:(id)json;
@end

@implementation Package
+ (instancetype)fromJSON:(id)json {
    if (![json isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *fields = json;
    id version = fields[@"version"];
    id name = fields[@"filename"];
    id hash = fields[@"sha256"];
    id size = fields[@"sizeBytes"];
    NSURL *url = HTTPSURL(fields[@"url"]);
    if (![version isKindOfClass:[NSString class]] || !Matches(version, @"\\A[0-9A-Za-z][0-9A-Za-z._-]{0,31}\\z") ||
        ![name isKindOfClass:[NSString class]] || !Matches(name, @"\\A[A-Za-z0-9][A-Za-z0-9._-]{0,100}\\.zip\\z") ||
        ![hash isKindOfClass:[NSString class]] || !Matches(hash, @"\\A[0-9a-fA-F]{64}\\z") ||
        ![size isKindOfClass:[NSNumber class]] || [size longLongValue] <= 0 ||
        [size longLongValue] > MaxPackageSize || [size doubleValue] != (double)[size longLongValue] || !url) {
        return nil;
    }
    Package *package = [Package new];
    package.version = version;
    package.name = name;
    package.digest = [hash lowercaseString];
    package.size = [size longLongValue];
    package.url = url;
    return package;
}
@end

static NSString *const LockKey = @"launcherAppLock";
static NSString *const ProfileKey = @"launcherProfile";
static NSString *const AvatarKey = @"launcherAvatar";
static NSString *const SoundDisabledKey = @"launcherSoundDisabled";
static NSString *const InstallKey = @"launcherInstallID";
static NSString *const WhitelistReceiptKey = @"launcherWhitelistReceipt";
static NSString *const WhitelistOriginKey = @"launcherWhitelistOrigin";

@interface ScriptRelay : NSObject <WKScriptMessageHandler>
@property (nonatomic, weak) id<WKScriptMessageHandler> target;
@end

@implementation ScriptRelay
- (void)userContentController:(WKUserContentController *)controller didReceiveScriptMessage:(WKScriptMessage *)message {
    [self.target userContentController:controller didReceiveScriptMessage:message];
}
@end

@interface HomeController : UIViewController <WKScriptMessageHandler, WKNavigationDelegate, PHPickerViewControllerDelegate>
@property (nonatomic, strong) WKWebView *web;
@property (nonatomic, strong) NSURL *entryURL;
@property (nonatomic, strong) UIView *lockScreen;
@property (nonatomic, strong) UIButton *unlockButton;
@property (nonatomic, strong) UILabel *lockHint;
@property (nonatomic, strong) LAContext *authentication;
@property (nonatomic, strong) NSURL *readyPackage;
@property (nonatomic) BOOL locked;
@property (nonatomic) BOOL loadingPackage;
@property (nonatomic) BOOL trackingWhitelist;
- (void)lockIfEnabled;
@end

@implementation HomeController
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskLandscape;
}

- (UIInterfaceOrientation)preferredInterfaceOrientationForPresentation {
    return UIInterfaceOrientationLandscapeRight;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.06 green:0.06 blue:0.08 alpha:1];
    self.view.tintColor = [UIColor colorWithRed:1 green:0.45 blue:0.5 alpha:1];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    ScriptRelay *relay = [ScriptRelay new];
    relay.target = self;
    WKWebViewConfiguration *config = [WKWebViewConfiguration new];
    config.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    [config.userContentController addScriptMessageHandler:relay name:@"fiveindo"];
    self.web = [[WKWebView alloc] initWithFrame:(CGRect){0} configuration:config];
    self.web.navigationDelegate = self;
    self.web.opaque = NO;
    self.web.backgroundColor = self.view.backgroundColor;
    self.web.scrollView.bounces = NO;
    self.web.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.web.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.web];
    [NSLayoutConstraint activateConstraints:@[
        [self.web.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.web.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.web.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.web.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    [self installLockScreen];
    [self lockIfEnabled];
    NSBundle *bundle = NSBundle.mainBundle;
    self.entryURL = [bundle URLForResource:@"index" withExtension:@"html" subdirectory:@"Interface"];
    if (self.entryURL) [self.web loadFileURL:self.entryURL allowingReadAccessToURL:bundle.resourceURL];
}

- (void)installLockScreen {
    self.lockScreen = [UIView new];
    self.lockScreen.backgroundColor = self.view.backgroundColor;
    self.lockScreen.hidden = YES;
    self.lockScreen.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.lockScreen];

    UILabel *title = [UILabel new];
    title.text = @"5IVEINDO terkunci";
    title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle2];
    title.textColor = UIColor.whiteColor;
    title.textAlignment = NSTextAlignmentCenter;
    title.numberOfLines = 0;

    self.lockHint = [UILabel new];
    self.lockHint.text = @"Gunakan autentikasi perangkat untuk melanjutkan.";
    self.lockHint.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.lockHint.textColor = UIColor.secondaryLabelColor;
    self.lockHint.textAlignment = NSTextAlignmentCenter;
    self.lockHint.numberOfLines = 0;

    UIButtonConfiguration *style = [UIButtonConfiguration filledButtonConfiguration];
    style.title = @"Buka 5IVEINDO";
    style.baseBackgroundColor = [UIColor colorWithRed:0.72 green:0.12 blue:0.2 alpha:1];
    style.baseForegroundColor = UIColor.whiteColor;
    self.unlockButton = [UIButton buttonWithConfiguration:style primaryAction:nil];
    [self.unlockButton addTarget:self action:@selector(unlock) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[title, self.lockHint, self.unlockButton]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.lockScreen addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [self.lockScreen.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.lockScreen.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.lockScreen.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.lockScreen.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [stack.centerXAnchor constraintEqualToAnchor:self.lockScreen.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.lockScreen.centerYAnchor],
        [stack.widthAnchor constraintEqualToAnchor:self.lockScreen.widthAnchor multiplier:0.75]
    ]];
}

- (void)lockIfEnabled {
    if (![NSUserDefaults.standardUserDefaults boolForKey:LockKey]) return;
    [self.authentication invalidate];
    self.authentication = nil;
    self.unlockButton.enabled = YES;
    self.locked = YES;
    self.web.hidden = YES;
    self.lockScreen.hidden = NO;
    if (self.presentedViewController) [self dismissViewControllerAnimated:NO completion:nil];
}

- (void)authenticate:(NSString *)reason completion:(void (^)(BOOL))completion {
    if (self.authentication) {
        completion(NO);
        return;
    }
    LAContext *context = [LAContext new];
    if (![context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:NULL]) {
        completion(NO);
        return;
    }
    self.authentication = context;
    [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:reason reply:^(BOOL success, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.authentication != context) return;
            self.authentication = nil;
            completion(success);
        });
    }];
}

- (void)unlock {
    self.unlockButton.enabled = NO;
    [self authenticate:@"Buka profil dan pengaturan 5IVEINDO." completion:^(BOOL success) {
        self.unlockButton.enabled = YES;
        if (!success) {
            self.lockHint.text = @"Autentikasi belum berhasil. Coba lagi dengan metode perangkatmu.";
            return;
        }
        self.lockHint.text = @"Gunakan autentikasi perangkat untuk melanjutkan.";
        self.locked = NO;
        self.lockScreen.hidden = YES;
        self.web.hidden = NO;
        [self syncProfile];
    }];
}

- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action
    decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSURL *destination = action.request.URL;
    BOOL localEntry = [destination.scheme isEqualToString:@"file"] &&
        [destination.path isEqualToString:self.entryURL.path];
    decisionHandler(localEntry ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    if (self.entryURL) {
        [webView loadFileURL:self.entryURL allowingReadAccessToURL:NSBundle.mainBundle.resourceURL];
    }
}

- (void)sendToPage:(NSDictionary *)state {
    NSData *data = [NSJSONSerialization dataWithJSONObject:state options:0 error:NULL];
    if (!data) return;
    NSString *json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    NSString *script = [NSString stringWithFormat:@"window.fiveIndo?.applyNative(%@)", json];
    [self.web evaluateJavaScript:script completionHandler:nil];
}

- (void)notice:(NSString *)message {
    [self sendToPage:@{@"notice":message}];
}

- (void)syncProfile {
    if (self.locked) return;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSDictionary *profile = [defaults dictionaryForKey:ProfileKey];
    NSData *avatar = [defaults dataForKey:AvatarKey];
    NSString *image = avatar ? [@"data:image/jpeg;base64," stringByAppendingString:[avatar base64EncodedStringWithOptions:0]] : @"";
    [self sendToPage:@{@"profile":@{
        @"username":profile[@"username"] ?: @"",
        @"displayName":profile[@"displayName"] ?: @"",
        @"avatar":image
    }, @"lock":@([defaults boolForKey:LockKey]), @"loading":@(self.loadingPackage),
        @"sound":@(![defaults boolForKey:SoundDisabledKey]), @"donationCodeReady":@([self donationCode] != nil)}];
}

- (void)saveProfile:(NSDictionary *)body {
    id username = body[@"username"];
    id displayName = body[@"displayName"];
    if (![username isKindOfClass:[NSString class]] || ![displayName isKindOfClass:[NSString class]]) return;
    NSString *name = [displayName stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!Matches(username, @"\\A[A-Za-z0-9_]{3,24}\\z") || !name.length || name.length > 32) {
        [self notice:@"Periksa format username dan panjang nama tampilan."];
        return;
    }
    [NSUserDefaults.standardUserDefaults setObject:@{@"username":username, @"displayName":name} forKey:ProfileKey];
    [self syncProfile];
    [self notice:@"Profil tersimpan di perangkat ini."];
}

- (void)chooseAvatar {
    PHPickerConfiguration *config = [PHPickerConfiguration new];
    config.selectionLimit = 1;
    config.filter = PHPickerFilter.imagesFilter;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *provider = results.firstObject.itemProvider;
    if (!provider) return;
    [provider loadDataRepresentationForTypeIdentifier:@"public.image" completionHandler:^(NSData *data, NSError *error) {
        NSData *jpeg = nil;
        if (data.length) {
            CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
            if (source) {
                NSDictionary *options = @{
                    (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
                    (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,
                    (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@320
                };
                CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
                if (thumbnail) {
                    jpeg = UIImageJPEGRepresentation([UIImage imageWithCGImage:thumbnail], 0.83);
                    CGImageRelease(thumbnail);
                }
                CFRelease(source);
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.locked) return;
            if (!jpeg) {
                [self notice:@"Foto belum dapat dibuka. Pilih foto lain atau periksa koneksi iCloud."];
                return;
            }
            [NSUserDefaults.standardUserDefaults setObject:jpeg forKey:AvatarKey];
            [self syncProfile];
            [self notice:@"Avatar diperbarui."];
        });
    }];
}

- (void)changeLock:(BOOL)enabled {
    [self authenticate:enabled ? @"Aktifkan kunci aplikasi 5IVEINDO." : @"Matikan kunci aplikasi 5IVEINDO." completion:^(BOOL success) {
        if (success) {
            [NSUserDefaults.standardUserDefaults setBool:enabled forKey:LockKey];
            [self notice:enabled ? @"Kunci aplikasi diaktifkan." : @"Kunci aplikasi dinonaktifkan."];
        } else {
            [self notice:@"Pengaturan belum berubah. Gunakan Face ID, Touch ID, atau kode perangkat."];
        }
        [self syncProfile];
    }];
}

- (NSURL *)statsEndpoint {
    NSURL *base = HTTPSURL([NSBundle.mainBundle objectForInfoDictionaryKey:@"FiveIndoStatsURL"]);
    if (!base || base.query.length || base.fragment.length) return nil;
    return [[base URLByAppendingPathComponent:@"api" isDirectory:YES] URLByAppendingPathComponent:@"whitelist" isDirectory:NO];
}

- (NSString *)donationCode {
    NSURL *endpoint = [self statsEndpoint];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (![endpoint.absoluteString isEqualToString:[defaults stringForKey:WhitelistOriginKey]]) return nil;
    return [defaults stringForKey:WhitelistReceiptKey];
}

- (void)recordWhitelist {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *install = [defaults stringForKey:InstallKey];
    if (!install.length) {
        install = [NSUUID UUID].UUIDString.lowercaseString;
        [defaults setObject:install forKey:InstallKey];
    }
    NSURL *endpoint = [self statsEndpoint];
    if (!endpoint || self.trackingWhitelist || [self donationCode]) return;

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:endpoint
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:8];
    request.HTTPMethod = @"POST";
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    request.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"installId":install} options:0 error:NULL];
    self.trackingWhitelist = YES;
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
        NSString *code = nil;
        if (!error && [http isKindOfClass:[NSHTTPURLResponse class]] && http.statusCode == 200 &&
            [http.URL.absoluteString isEqualToString:endpoint.absoluteString] && data.length && data.length < 8192) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            if ([json isKindOfClass:[NSDictionary class]]) {
                id received = ((NSDictionary *)json)[@"code"];
                if ([received isKindOfClass:[NSString class]] && Matches(received, @"\\A5I-[A-F0-9]{24}\\z")) code = received;
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.trackingWhitelist = NO;
            if (code) {
                [defaults setObject:code forKey:WhitelistReceiptKey];
                [defaults setObject:endpoint.absoluteString forKey:WhitelistOriginKey];
                if (!self.locked) [self sendToPage:@{@"donationCodeReady":@YES}];
            }
        });
    }] resume];
}

- (void)openResource:(NSString *)resource {
    if (self.presentedViewController) return;
    NSString *address = @{
        @"rules":@"https://imeroleplay.com/#rules",
        @"donate":@"https://bagibagi.co/gtavcommunity"
    }[resource];
    NSURL *url = HTTPSURL(address);
    if (!url) return;
    if ([resource isEqualToString:@"donate"]) {
        NSString *code = [self donationCode];
        if (code.length) [UIPasteboard generalPasteboard].string = code;
    }
    SFSafariViewController *browser = [[SFSafariViewController alloc] initWithURL:url];
    [self presentViewController:browser animated:YES completion:nil];
}

- (void)userContentController:(WKUserContentController *)controller didReceiveScriptMessage:(WKScriptMessage *)message {
    if (!message.frameInfo.isMainFrame || self.locked || ![message.name isEqualToString:@"fiveindo"] ||
        ![message.body isKindOfClass:[NSDictionary class]]) return;
    NSDictionary *body = message.body;
    id action = body[@"action"];
    if (![action isKindOfClass:[NSString class]]) return;
    if ([action isEqualToString:@"ready"]) {
        [self syncProfile];
        if ([NSUserDefaults.standardUserDefaults stringForKey:InstallKey].length) [self recordWhitelist];
    } else if ([action isEqualToString:@"whitelist"]) {
        [self recordWhitelist];
    } else if ([action isEqualToString:@"sound"] && [body[@"enabled"] isKindOfClass:[NSNumber class]]) {
        [NSUserDefaults.standardUserDefaults setBool:![body[@"enabled"] boolValue] forKey:SoundDisabledKey];
    } else if ([action isEqualToString:@"profile"]) {
        [self saveProfile:body];
    } else if ([action isEqualToString:@"lock"] && [body[@"enabled"] isKindOfClass:[NSNumber class]]) {
        [self changeLock:[body[@"enabled"] boolValue]];
    } else if ([action isEqualToString:@"copy"]) {
        [self copyServer];
    } else if (!self.presentedViewController) {
        if ([action isEqualToString:@"avatar"]) [self chooseAvatar];
        else if ([action isEqualToString:@"prepare"] && !self.loadingPackage) [self prepareSession];
        else if ([action isEqualToString:@"manifest"] && !self.loadingPackage) [self configure];
        else [self openResource:action];
    }
}

- (void)setLoading:(BOOL)loading {
    self.loadingPackage = loading;
    [self sendToPage:@{@"loading":@(loading)}];
}

- (void)copyServer {
    [UIPasteboard generalPasteboard].string = ServerAddress;
    [self notice:@"Alamat disalin. Tempel di GTA Online → Server Komunitas."];
}

- (void)configure {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Paket RP"
        message:@"Masukkan URL HTTPS manifest dari admin. Kosongkan untuk mematikan pemeriksaan paket."
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"https://…/manifest.json";
        field.text = [defaults stringForKey:ManifestKey];
        field.keyboardType = UIKeyboardTypeURL;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Batal" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *sheet = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"Simpan" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *value = [sheet.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (value.length && !HTTPSURL(value)) {
            [self notice:@"URL manifest tidak valid. Masukkan alamat HTTPS lengkap."];
            return;
        }
        if (value.length) [defaults setObject:value forKey:ManifestKey];
        else [defaults removeObjectForKey:ManifestKey];
        self.readyPackage = nil;
        [self notice:value.length ? @"URL manifest tersimpan." : @"Pemeriksaan paket RP dimatikan."];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)prepareSession {
    NSURL *url = HTTPSURL([NSUserDefaults.standardUserDefaults stringForKey:ManifestKey]);
    if (!url) {
        [self showInstructions];
        return;
    }
    self.readyPackage = nil;
    [self setLoading:YES];
    [self notice:@"Memeriksa paket RP…"];
    NSURLRequest *request = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20];
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:
        ^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
        Package *package = nil;
        if (!error && [http isKindOfClass:[NSHTTPURLResponse class]] && http.statusCode == 200 &&
            HTTPSURL(http.URL.absoluteString) && data.length > 0 && data.length <= 65536) {
            package = [Package fromJSON:[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]];
        }
        NSURL *cached = package ? [self localURL:package create:NO] : nil;
        BOOL current = [FileHash(cached) isEqualToString:package.digest];

        dispatch_async(dispatch_get_main_queue(), ^{
            [self setLoading:NO];
            if (!package) {
                [self notice:@"Manifest tidak dapat dibaca. Periksa koneksi atau URL paket."];
                return;
            }
            if (current) {
                self.readyPackage = cached;
                [self notice:[NSString stringWithFormat:@"Paket %@ siap diekspor.", package.version]];
                [self showInstructions];
                return;
            }
            [self notice:[NSString stringWithFormat:@"Paket %@ tersedia.", package.version]];
            [self offerDownload:package];
        });
    }] resume];
}

- (NSURL *)localURL:(Package *)package create:(BOOL)create {
    NSFileManager *manager = NSFileManager.defaultManager;
    NSURL *root = [[manager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
    NSURL *folder = [[root URLByAppendingPathComponent:@"Paket RP" isDirectory:YES]
        URLByAppendingPathComponent:package.version isDirectory:YES];
    if (create && ![manager createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:NULL]) return nil;
    return [folder URLByAppendingPathComponent:package.name isDirectory:NO];
}

- (void)offerDownload:(Package *)package {
    if (self.locked || self.presentedViewController) return;
    NSString *size = [NSByteCountFormatter stringFromByteCount:package.size countStyle:NSByteCountFormatterCountStyleFile];
    NSString *message = [NSString stringWithFormat:@"%@ · %@\nDisimpan di File → Di iPhone Saya → 5IVEINDO.", package.name, size];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Unduh paket RP?" message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Nanti" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Unduh" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self download:package];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)download:(Package *)package {
    [self setLoading:YES];
    [self notice:@"Mengunduh paket RP…"];
    [[NSURLSession.sharedSession downloadTaskWithURL:package.url completionHandler:
        ^(NSURL *temporary, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
        NSURL *saved = nil;
        NSString *failure = @"Unduhan gagal. Coba lagi setelah koneksi stabil.";
        if (!error && temporary && [http isKindOfClass:[NSHTTPURLResponse class]] &&
            http.statusCode == 200 && HTTPSURL(http.URL.absoluteString)) {
            NSFileManager *manager = NSFileManager.defaultManager;
            NSDictionary *attributes = [manager attributesOfItemAtPath:temporary.path error:NULL];
            if ([attributes fileSize] != (unsigned long long)package.size || ![FileHash(temporary) isEqualToString:package.digest]) {
                failure = @"Ukuran atau SHA-256 paket berbeda dari manifest. Hubungi admin.";
            } else {
                NSURL *target = [self localURL:package create:YES];
                if (target) {
                    BOOL exists = [manager fileExistsAtPath:target.path];
                    BOOL written = exists ?
                        [manager replaceItemAtURL:target withItemAtURL:temporary backupItemName:nil options:0 resultingItemURL:NULL error:NULL] :
                        [manager moveItemAtURL:temporary toURL:target error:NULL];
                    if (written) saved = target;
                }
                failure = @"Paket sudah diverifikasi, tetapi gagal disimpan di File.";
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [self setLoading:NO];
            self.readyPackage = saved;
            [self notice:saved ? [NSString stringWithFormat:@"Paket %@ siap diekspor.", package.version] : failure];
            if (saved) [self showInstructions];
        });
    }] resume];
}

- (void)showInstructions {
    if (self.locked || self.presentedViewController) return;
    NSString *message = @"Buka launcher GTA. Pilih GTA Online → Server Komunitas, tempel alamat server, lalu masuk ke sesi Indonesia.";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Masuk ke server" message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Salin alamat" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self copyServer];
    }]];
    if (self.readyPackage) {
        [alert addAction:[UIAlertAction actionWithTitle:@"Bagikan ZIP" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[self.readyPackage] applicationActivities:nil];
            share.popoverPresentationController.sourceView = self.view;
            [self presentViewController:share animated:YES completion:nil];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Tutup" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
@end

@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation SceneDelegate
- (void)sceneDidEnterBackground:(UIScene *)scene {
    [(HomeController *)self.window.rootViewController lockIfEnabled];
}
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [HomeController new];
    [self.window makeKeyAndVisible];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AppDelegate
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
