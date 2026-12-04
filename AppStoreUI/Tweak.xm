#import <UIKit/UIKit.h>

#define SHARED_PATH @"/tmp/com.vyacheslav20k.downgrader.plist"

@interface UIControl (AppDowngrader12)
- (void)ad12_handleLongPress:(UILongPressGestureRecognizer *)gesture;
- (void)ad12_showManualInputAlert:(UIViewController *)topVC;
- (void)ad12_fetchVersionsFromWeb:(UIViewController *)topVC;
- (void)ad12_triggerDownloadWithBuildID:(long long)buildID;
- (NSString *)ad12_extractTrackID;
@end

static void attachLongPressToButton(UIControl *button) {
    if (!button || button.tag == 998877) return;
    button.tag = 998877;

    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:button action:@selector(ad12_handleLongPress:)];
    longPress.minimumPressDuration = 0.6;
    [button addGestureRecognizer:longPress];
}

@implementation UIControl (AppDowngrader12)

- (UIViewController *)ad12_topViewController {
    UIViewController *topVC = [UIApplication sharedApplication].keyWindow.rootViewController;
    while (topVC.presentedViewController) {
        topVC = topVC.presentedViewController;
    }
    return topVC;
}

- (NSString *)ad12_extractTrackID {
    UIResponder *responder = self;
    while (responder) {
        NSString *desc = [responder description];
        NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"id(\\d{6,12})" options:0 error:nil];
        NSTextCheckingResult *match = [regex firstMatchInString:desc options:0 range:NSMakeRange(0, desc.length)];
        if (match) {
            return [desc substringWithRange:[match rangeAtIndex:1]];
        }
        responder = [responder nextResponder];
    }
    return nil;
}

- (void)ad12_handleLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan) return;

    UIImpactFeedbackGenerator *haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [haptic impactOccurred];

    UIViewController *topVC = [self ad12_topViewController];

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"AppDowngrader12"
                                                                   message:@"Выберите способ установки версии:"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];

    UIAlertAction *autoAction = [UIAlertAction actionWithTitle:@"Список версий (Авто-поиск)" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self ad12_fetchVersionsFromWeb:topVC];
    }];

    UIAlertAction *manualAction = [UIAlertAction actionWithTitle:@"Ввести Build ID вручную" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [self ad12_showManualInputAlert:topVC];
    }];

    UIAlertAction *cancelAction = [UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil];

    [sheet addAction:autoAction];
    [sheet addAction:manualAction];
    [sheet addAction:cancelAction];

    sheet.popoverPresentationController.sourceView = self;
    sheet.popoverPresentationController.sourceRect = self.bounds;

    [topVC presentViewController:sheet animated:YES completion:nil];
}

- (void)ad12_showManualInputAlert:(UIViewController *)topVC {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Ручной ввод Build ID"
                                                                   message:@"Введите внешний идентификатор версии:"
                                                            preferredStyle:UIAlertControllerStyleAlert];

    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.placeholder = @"Например: 862467554";
        textField.keyboardType = UIKeyboardTypeNumberPad;
        textField.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];

    UIAlertAction *installAction = [UIAlertAction actionWithTitle:@"Установить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        long long buildID = [alert.textFields.firstObject.text longLongValue];
        if (buildID > 0) {
            [self ad12_triggerDownloadWithBuildID:buildID];
        }
    }];

    [alert addAction:installAction];
    [alert addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [topVC presentViewController:alert animated:YES completion:nil];
}

- (void)ad12_fetchVersionsFromWeb:(UIViewController *)topVC {
    NSString *trackID = [self ad12_extractTrackID];
    if (!trackID) {
        UIAlertController *err = [UIAlertController alertControllerWithTitle:@"Ошибка"
                                                                     message:@"Откройте страницу самого приложения или введите Build ID вручную."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [err addAction:[UIAlertAction actionWithTitle:@"ОК" style:UIAlertActionStyleDefault handler:nil]];
        [topVC presentViewController:err animated:YES completion:nil];
        return;
    }

    NSString *urlStr = [NSString stringWithFormat:@"https://apis.bilin.eu.org/history/%@", trackID];
    NSURL *url = [NSURL URLWithString:urlStr];

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error || !data) {
                [self ad12_showManualInputAlert:topVC];
                return;
            }

            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSArray *versions = json[@"data"];

            if (![versions isKindOfClass:[NSArray class]] || versions.count == 0) {
                [self ad12_showManualInputAlert:topVC];
                return;
            }

            UIAlertController *listAlert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Версии (ID: %@)", trackID]
                                                                               message:@"Выберите нужную сборку:"
                                                                        preferredStyle:UIAlertControllerStyleActionSheet];

            NSUInteger limit = MIN(versions.count, 25);
            for (NSUInteger i = 0; i < limit; i++) {
                NSDictionary *item = versions[i];
                NSString *verStr = item[@"bundle_version"] ?: @"Неизвестно";
                NSString *extId = [NSString stringWithFormat:@"%@", item[@"external_identifier"]];
                long long parsedId = [extId longLongValue];

                NSString *title = [NSString stringWithFormat:@"v%@ (%@)", verStr, extId];
                UIAlertAction *verAction = [UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                    if (parsedId > 0) {
                        [self ad12_triggerDownloadWithBuildID:parsedId];
                    }
                }];
                [listAlert addAction:verAction];
            }

            [listAlert addAction:[UIAlertAction actionWithTitle:@"Ввести вручную..." style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                [self ad12_showManualInputAlert:topVC];
            }]];
            [listAlert addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];

            listAlert.popoverPresentationController.sourceView = self;
            listAlert.popoverPresentationController.sourceRect = self.bounds;
            [topVC presentViewController:listAlert animated:YES completion:nil];
        });
    }];
    [task resume];
}

- (void)ad12_triggerDownloadWithBuildID:(long long)buildID {
    NSDictionary *payload = @{
        @"TargetBuildID": @(buildID),
        @"Timestamp": @([[NSDate date] timeIntervalSince1970])
    };
    NSData *plistData = [NSPropertyListSerialization dataWithPropertyList:payload
                                                                  format:NSPropertyListXMLFormat_v1_0
                                                                 options:0
                                                                   error:nil];
    if (plistData) {
        [[NSFileManager defaultManager] createFileAtPath:SHARED_PATH
                                                contents:plistData
                                              attributes:@{NSFilePosixPermissions: @0666}];
    }
    [self sendActionsForControlEvents:UIControlEventTouchUpInside];
}

@end

%hook ASOfferButton
- (void)didMoveToWindow {
    %orig;
    attachLongPressToButton((UIControl *)self);
}
%end

%hook SKUIItemOfferButton
- (void)didMoveToWindow {
    %orig;
    attachLongPressToButton((UIControl *)self);
}
%end
