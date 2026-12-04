#import <Foundation/Foundation.h>

#define SHARED_PATH @"/tmp/com.vyacheslav20k.downgrader.plist"

static NSNumber *consumeTargetBuildID(void) {
    NSDictionary *data = [NSDictionary dictionaryWithContentsOfFile:SHARED_PATH];
    if (!data) return nil;

    NSNumber *buildID = data[@"TargetBuildID"];
    NSTimeInterval ts = [data[@"Timestamp"] doubleValue];
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];

    [[NSFileManager defaultManager] removeItemAtPath:SHARED_PATH error:nil];

    if (buildID && [buildID longLongValue] > 0 && (now - ts) < 20.0) {
        return buildID;
    }
    return nil;
}

@interface SSDownloadMetadata : NSObject
- (void)setValue:(id)value forMetadataKey:(NSString *)key;
- (id)valueForMetadataKey:(NSString *)key;
@end

@interface SSPurchase : NSObject
@property (copy) SSDownloadMetadata *downloadMetadata;
@property (copy) NSDictionary *requestParameters;
@end

%hook SSPurchase

- (void)setDownloadMetadata:(SSDownloadMetadata *)metadata {
    NSNumber *targetID = consumeTargetBuildID();
    if (targetID && metadata) {
        [metadata setValue:targetID forMetadataKey:@"softwareVersionExternalIdentifier"];

        NSMutableDictionary *params = [self.requestParameters mutableCopy] ?: [NSMutableDictionary new];
        params[@"appExtVrsId"] = [targetID stringValue];
        self.requestParameters = params;
    }
    %orig(metadata);
}

%end

@interface SSMutableURLRequestProperties : NSObject
- (void)setValue:(id)value forRequestParameter:(NSString *)parameter;
- (NSDictionary *)requestParameters;
@end

%hook SSMutableURLRequestProperties

- (void)setRequestParameters:(NSDictionary *)parameters {
    if (parameters[@"salableAdamId"] || parameters[@"adamId"] || parameters[@"appExtVrsId"]) {
        NSNumber *targetID = consumeTargetBuildID();
        if (targetID) {
            NSMutableDictionary *mutableParams = [parameters mutableCopy];
            mutableParams[@"appExtVrsId"] = [targetID stringValue];
            %orig(mutableParams);
            return;
        }
    }
    %orig(parameters);
}

%end
