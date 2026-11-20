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
@property (nonatomic, strong) UIStackView *panel;
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, strong) UIButton *play;
@property (nonatomic, strong) UIButton *settings;
@property (nonatomic, strong) NSURL *readyPackage;
@end

@implementation HomeController
- (UILabel *)label:(NSString *)text style:(UIFontTextStyle)style color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = color;
    label.font = [UIFont preferredFontForTextStyle:style];
    label.adjustsFontForContentSizeCategory = YES;
    label.numberOfLines = 0;
    return label;
}

- (UIButton *)button:(NSString *)title action:(SEL)action primary:(BOOL)primary {
    UIButtonConfiguration *configuration = primary ? [UIButtonConfiguration filledButtonConfiguration] :
        [UIButtonConfiguration tintedButtonConfiguration];
    configuration.title = title;
    configuration.buttonSize = UIButtonConfigurationSizeLarge;
    configuration.baseBackgroundColor = [UIColor colorWithRed:0.38 green:0.91 blue:0.73 alpha:1];
    configuration.baseForegroundColor = primary ? UIColor.blackColor : UIColor.whiteColor;
    UIButton *button = [UIButton buttonWithConfiguration:configuration primaryAction:nil];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.055 green:0.075 blue:0.10 alpha:1];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;

    self.panel = [UIStackView new];
    self.panel.axis = UILayoutConstraintAxisVertical;
    self.panel.spacing = 14;
    self.panel.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:self.panel];
    UILayoutGuide *content = scroll.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.panel.topAnchor constraintEqualToAnchor:content.topAnchor constant:36],
        [self.panel.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-28],
        [self.panel.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:24],
        [self.panel.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-24],
        [self.panel.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-48]
    ]];

    UIColor *accent = [UIColor colorWithRed:0.38 green:0.91 blue:0.73 alpha:1];
    UILabel *brand = [self label:@"5IVEINDO" style:UIFontTextStyleLargeTitle color:accent];
    brand.font = [UIFontMetrics.defaultMetrics scaledFontForFont:[UIFont systemFontOfSize:43 weight:UIFontWeightHeavy]];
    [self.panel addArrangedSubview:brand];
    [self.panel addArrangedSubview:[self label:@"Roleplay Indonesia" style:UIFontTextStyleTitle2 color:UIColor.whiteColor]];
    UILabel *address = [self label:ServerAddress style:UIFontTextStyleSubheadline color:UIColor.secondaryLabelColor];
    [self.panel addArrangedSubview:address];
    [self.panel setCustomSpacing:28 afterView:address];

    self.play = [self button:@"Siapkan sesi" action:@selector(prepareSession) primary:YES];
    self.settings = [self button:@"Pengaturan paket RP" action:@selector(configure) primary:NO];
    [self.panel addArrangedSubview:self.play];
    [self.panel addArrangedSubview:[self button:@"Salin alamat server" action:@selector(copyServer) primary:NO]];
    [self.panel addArrangedSubview:self.settings];
    self.status = [self label:@"" style:UIFontTextStyleFootnote color:UIColor.secondaryLabelColor];
    [self.panel addArrangedSubview:self.status];
    [self updateStatus];
}

- (void)updateStatus {
    self.status.text = [[NSUserDefaults standardUserDefaults] stringForKey:ManifestKey].length ?
        @"Siapkan sesi untuk memeriksa paket terbaru dari server komunitas." :
        @"Tambahkan URL manifest dari admin untuk mengaktifkan pemeriksaan paket RP.";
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
