#ifdef FIVEINDO_CROSS_BUILD
#import "iOSInterfaces.h"
#else
#import <UIKit/UIKit.h>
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

@interface HomeController : UIViewController
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, strong) UIButton *play;
@property (nonatomic, strong) UIButton *settings;
@property (nonatomic, strong) UIStackView *dashboard;
@property (nonatomic, strong) NSLayoutConstraint *splitWidth;
@property (nonatomic, strong) NSLayoutConstraint *dashboardMinHeight;
@property (nonatomic, strong) NSURL *readyPackage;
@end

@implementation HomeController
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskLandscape;
}

- (UIInterfaceOrientation)preferredInterfaceOrientationForPresentation {
    return UIInterfaceOrientationLandscapeRight;
}

- (UILabel *)label:(NSString *)text style:(UIFontTextStyle)style color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    label.font = [UIFont preferredFontForTextStyle:style];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    return label;
}

- (UIButton *)button:(NSString *)title symbol:(NSString *)symbol action:(SEL)action primary:(BOOL)primary {
    UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
    configuration.title = title;
    configuration.image = [UIImage systemImageNamed:symbol];
    configuration.imagePadding = 6;
    configuration.buttonSize = UIButtonConfigurationSizeMedium;
    configuration.baseBackgroundColor = primary ? [UIColor colorWithRed:0.78 green:0.04 blue:0.07 alpha:1] :
        [UIColor colorWithRed:0.14 green:0.14 blue:0.16 alpha:1];
    configuration.baseForegroundColor = UIColor.whiteColor;
    UIButton *button = [UIButton buttonWithConfiguration:configuration primaryAction:nil];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.033 green:0.033 blue:0.04 alpha:1];
    self.view.tintColor = [UIColor colorWithRed:1 green:0.36 blue:0.39 alpha:1];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    UIScrollView *scroll = [UIScrollView new];
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    UILayoutGuide *content = scroll.contentLayoutGuide;
    UILayoutGuide *frame = scroll.frameLayoutGuide;

    UIImageView *artwork = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"BrandLandscape.jpg"]];
    artwork.contentMode = UIViewContentModeScaleAspectFit;
    artwork.backgroundColor = UIColor.blackColor;
    artwork.clipsToBounds = YES;
    artwork.layer.cornerRadius = 14;
    artwork.isAccessibilityElement = YES;
    artwork.accessibilityLabel = @"5IVEINDO Roleplay";
    [artwork setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [artwork setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [artwork setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisVertical];

    UIView *card = [UIView new];
    card.backgroundColor = [UIColor colorWithRed:0.074 green:0.074 blue:0.085 alpha:1];
    card.layer.cornerRadius = 14;

    UIStackView *controls = [UIStackView new];
    controls.axis = UILayoutConstraintAxisVertical;
    controls.spacing = 8;
    controls.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:controls];

    UILabel *heading = [self label:@"Server Indonesia" style:UIFontTextStyleTitle2 color:UIColor.whiteColor];
    heading.accessibilityTraits = UIAccessibilityTraitHeader;
    [controls addArrangedSubview:heading];
    UILabel *address = [self label:ServerAddress style:UIFontTextStyleSubheadline color:UIColor.secondaryLabelColor];
    [controls addArrangedSubview:address];
    [controls setCustomSpacing:16 afterView:address];

    self.play = [self button:@"Siapkan sesi" symbol:@"play.fill" action:@selector(prepareSession) primary:YES];
    [controls addArrangedSubview:self.play];

    UIButton *copy = [self button:@"Salin" symbol:@"doc.on.doc" action:@selector(copyServer) primary:NO];
    copy.accessibilityLabel = @"Salin alamat server";
    self.settings = [self button:@"Paket RP" symbol:@"slider.horizontal.3" action:@selector(configure) primary:NO];
    UIStackView *actions = [[UIStackView alloc] initWithArrangedSubviews:@[copy, self.settings]];
    actions.axis = UILayoutConstraintAxisHorizontal;
    actions.distribution = UIStackViewDistributionFillEqually;
    actions.spacing = 8;
    [controls addArrangedSubview:actions];

    self.status = [self label:@"" style:UIFontTextStyleFootnote color:UIColor.secondaryLabelColor];
    [controls addArrangedSubview:self.status];

    self.dashboard = [[UIStackView alloc] initWithArrangedSubviews:@[artwork, card]];
    self.dashboard.axis = UILayoutConstraintAxisHorizontal;
    self.dashboard.alignment = UIStackViewAlignmentCenter;
    self.dashboard.spacing = 16;
    self.dashboard.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:self.dashboard];

    self.splitWidth = [artwork.widthAnchor constraintEqualToAnchor:self.dashboard.widthAnchor multiplier:0.54];
    self.dashboardMinHeight = [self.dashboard.heightAnchor constraintGreaterThanOrEqualToAnchor:frame.heightAnchor constant:-28];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.dashboard.topAnchor constraintEqualToAnchor:content.topAnchor constant:14],
        [self.dashboard.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-14],
        [self.dashboard.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:14],
        [self.dashboard.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-14],
        [self.dashboard.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-28],
        self.dashboardMinHeight,
        [artwork.heightAnchor constraintEqualToAnchor:artwork.widthAnchor multiplier:0.5],
        self.splitWidth,
        [controls.topAnchor constraintEqualToAnchor:card.topAnchor constant:16],
        [controls.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-16],
        [controls.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [controls.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16]
    ]];
    [self updateStatus];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    // A resized iPad window can be narrower than a landscape iPhone.
    BOOL stacked = self.dashboard.bounds.size.width < 530;
    UILayoutConstraintAxis axis = stacked ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
    if (self.dashboard.axis == axis) return;
    self.splitWidth.active = NO;
    self.dashboardMinHeight.active = NO;
    self.dashboard.axis = axis;
    self.dashboard.alignment = stacked ? UIStackViewAlignmentFill : UIStackViewAlignmentCenter;
    self.dashboardMinHeight.active = !stacked;
    self.splitWidth.active = !stacked;
}

- (void)updateStatus {
    self.status.text = [[NSUserDefaults standardUserDefaults] stringForKey:ManifestKey].length ?
        @"Siapkan sesi untuk memeriksa paket terbaru." :
        @"Paket RP belum dikonfigurasi.";
}

- (void)setLoading:(BOOL)loading {
    self.play.enabled = !loading;
    self.settings.enabled = !loading;
}

- (void)copyServer {
    [UIPasteboard generalPasteboard].string = ServerAddress;
    self.status.text = @"Alamat disalin. Tempel di GTA Online → Server Komunitas.";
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
            self.status.text = @"URL manifest tidak valid. Masukkan alamat HTTPS lengkap.";
            return;
        }
        if (value.length) [defaults setObject:value forKey:ManifestKey];
        else [defaults removeObjectForKey:ManifestKey];
        self.readyPackage = nil;
        [self updateStatus];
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
    self.status.text = @"Memeriksa paket RP…";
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
                self.status.text = @"Manifest tidak dapat dibaca. Periksa koneksi atau URL paket.";
                return;
            }
            if (current) {
                self.readyPackage = cached;
                self.status.text = [NSString stringWithFormat:@"Paket %@ siap diekspor.", package.version];
                [self showInstructions];
                return;
            }
            self.status.text = [NSString stringWithFormat:@"Paket %@ tersedia.", package.version];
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
    self.status.text = @"Mengunduh paket RP…";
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
            self.status.text = saved ? [NSString stringWithFormat:@"Paket %@ siap diekspor.", package.version] : failure;
            if (saved) [self showInstructions];
        });
    }] resume];
}

- (void)showInstructions {
    NSString *message = @"Buka launcher GTA. Pilih GTA Online → Server Komunitas, tempel alamat server, lalu masuk ke sesi Indonesia.";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Masuk ke server" message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Salin alamat" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self copyServer];
    }]];
    if (self.readyPackage) {
        [alert addAction:[UIAlertAction actionWithTitle:@"Bagikan ZIP" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[self.readyPackage] applicationActivities:nil];
            share.popoverPresentationController.sourceView = self.play;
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
