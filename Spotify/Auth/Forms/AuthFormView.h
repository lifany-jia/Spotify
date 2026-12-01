#import <UIKit/UIKit.h>

@interface AuthFormView : UIScrollView
@property (nonatomic, strong, readonly) UIStackView *stack;
@end

UIButton *AuthFormButton(NSString *title, BOOL primary);
UITextField *AuthFormField(NSString *placeholder, UITextContentType contentType, UIKeyboardType keyboardType, BOOL secure);
