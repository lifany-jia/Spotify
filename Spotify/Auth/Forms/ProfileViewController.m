#import "ProfileViewController.h"
#import "AuthAvatarView.h"
#import "AuthFormView.h"
#import "../../Theme/SpotifyTheme.h"
#import <ImageIO/ImageIO.h>
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface ProfileViewController () <PHPickerViewControllerDelegate, UITextFieldDelegate>
@property (nonatomic, strong) id<AuthService> service;
@property (nonatomic, strong) AuthFormView *form;
@property (nonatomic, strong) AuthAvatarView *avatar;
@property (nonatomic, strong) UITextField *name;
@property (nonatomic, strong) UILabel *errorLabel;
@property (nonatomic, strong) UIButton *choosePhoto;
@property (nonatomic, strong) UIButton *saveButton;
@property (nonatomic, copy) NSData *avatarData;
@end

@implementation ProfileViewController

- (instancetype)initWithService:(id<AuthService>)service {
    self = [super initWithNibName:nil bundle:nil];
    if (self) _service = service;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"个人资料";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    AuthProfile *profile = self.service.currentProfile;
    self.avatarData = profile.avatarData;

    self.form = [AuthFormView new];
    self.form.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.form];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.form.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.form.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.form.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.form.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
    ]];
    self.avatar = [[AuthAvatarView alloc] initWithSize:SpotifyProfileAvatarSize];
    [self.avatar showProfile:profile];
    self.choosePhoto = AuthFormButton(@"从相册更换头像", NO);
    [self.choosePhoto addTarget:self action:@selector(openPhotos) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *picture = [[UIStackView alloc] initWithArrangedSubviews:@[self.avatar, self.choosePhoto]];
    picture.axis = UILayoutConstraintAxisVertical;
    picture.alignment = UIStackViewAlignmentCenter;
    picture.spacing = SpotifySpaceLarge;
    [self.form.stack addArrangedSubview:picture];
    [self.form.stack setCustomSpacing:SpotifySpaceXLarge afterView:picture];

    UILabel *label = [SpotifyTheme labelForTextStyle:UIFontTextStyleHeadline color:SpotifyTheme.textColor];
    label.text = @"显示名称";
    [self.form.stack addArrangedSubview:label];
    [self.form.stack setCustomSpacing:SpotifySpaceMedium afterView:label];
    self.name = AuthFormField(@"显示名称", UITextContentTypeNickname, UIKeyboardTypeDefault, NO);
    self.name.text = profile.name;
    self.name.delegate = self;
    self.name.returnKeyType = UIReturnKeyDone;
    self.name.accessibilityIdentifier = @"profile.name";
    [self.form.stack addArrangedSubview:self.name];

    UILabel *identity = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
    identity.numberOfLines = 0;
    identity.text = profile.email ?: profile.phone ?: @"使用网易云登录";
    [self.form.stack addArrangedSubview:identity];

    self.errorLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.authErrorColor];
    self.errorLabel.numberOfLines = 0;
    self.errorLabel.hidden = YES;
    [self.form.stack addArrangedSubview:self.errorLabel];

    self.saveButton = AuthFormButton(@"保存资料", YES);
    [self.saveButton addTarget:self action:@selector(save) forControlEvents:UIControlEventTouchUpInside];
    [self.form.stack addArrangedSubview:self.saveButton];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.name.isFirstResponder) {
        CGRect rect = [self.name convertRect:self.name.bounds toView:self.form];
        [self.form scrollRectToVisible:CGRectInset(rect, 0, -SpotifySpaceMedium) animated:NO];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField.markedTextRange) return YES;
    [self save];
    return NO;
}

- (void)openPhotos {
    [self.view endEditing:YES];
    PHPickerConfiguration *configuration = [[PHPickerConfiguration alloc] initWithPhotoLibrary:PHPhotoLibrary.sharedPhotoLibrary];
    configuration.filter = PHPickerFilter.imagesFilter;
    configuration.selectionLimit = 1;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:configuration];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    NSItemProvider *provider = results.firstObject.itemProvider;
    if (!provider) return;
    self.choosePhoto.enabled = NO;
    self.saveButton.enabled = NO;
    [self showError:nil];
    __weak typeof(self) weakSelf = self;
    [provider loadFileRepresentationForTypeIdentifier:UTTypeImage.identifier completionHandler:^(NSURL *url, NSError *error) {
        NSData *data = url ? [ProfileViewController thumbnailAtURL:url] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) self = weakSelf;
            if (!self) return;
            self.choosePhoto.enabled = YES;
            self.saveButton.enabled = YES;
            if (data) {
                self.avatarData = data;
                [self.avatar showPhotoData:data];
            } else {
                [self showError:@"无法读取这张照片，请重新选择"];
            }
        });
    }];
}

+ (NSData *)thumbnailAtURL:(NSURL *)url {
    CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!source) return nil;
    NSDictionary *options = @{(__bridge id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
                              (__bridge id)kCGImageSourceCreateThumbnailWithTransform: @YES,
                              (__bridge id)kCGImageSourceThumbnailMaxPixelSize: @512};
    CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    CFRelease(source);
    if (!thumbnail) return nil;
    UIImage *image = [UIImage imageWithCGImage:thumbnail];
    CGImageRelease(thumbnail);
    return UIImageJPEGRepresentation(image, 0.85);
}

- (void)save {
    if (!self.saveButton.enabled) return;
    [self.view endEditing:YES];
    NSError *error = nil;
    if ([self.service updateName:self.name.text ?: @"" avatarData:self.avatarData error:&error]) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self showError:error.localizedDescription];
    }
}

- (void)showError:(NSString *)message {
    self.errorLabel.text = message;
    self.errorLabel.hidden = !message;
    if (message) UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, message);
}

@end
