// Optional, read-only MediaRemote query, isolated in the existing adapter process.
// A missing selector, an empty queue or a slow player must not block the notch.
#import <Foundation/Foundation.h>
#import "adapter/globals.h"

@protocol QueueAccess
- (instancetype)initWithOrigin:(id)origin;
- (instancetype)initWithConfiguration:(id)configuration;
+ (id)defaultPlaybackQueueRequestWithRange:(NSRange)range;
- (void)beginLoadingUpdates;
- (void)endLoadingUpdates;
@end

static id field(id object, NSString *key) {
    return [object respondsToSelector:NSSelectorFromString(key)] ? [object valueForKey:key] : nil;
}

static NSString *textField(id value) {
    return [value isKindOfClass:NSString.class] && [value length] <= 2048 ? value : @"";
}

static NSDictionary *snapshot(void) {
    if (!g_mediaRemote.getLocalOrigin) return nil;
    Class<QueueAccess> requestType = (Class)NSClassFromString(@"MRPlaybackQueueRequest");
    Class configType = NSClassFromString(@"MRNowPlayingControllerConfiguration");
    Class controllerType = NSClassFromString(@"MRNowPlayingController");
    if (!requestType || !configType || !controllerType) return nil;
    id origin = g_mediaRemote.getLocalOrigin();
    if (!origin) return nil;
    id config = [(id<QueueAccess>)[configType alloc] initWithOrigin:origin];
    NSInteger start = NSProcessInfo.processInfo.environment[@"KNOTCH_QUEUE_START"].integerValue;
    if (start < 0 || start > 1000000) start = 0;
    id request = [requestType defaultPlaybackQueueRequestWithRange:NSMakeRange(start, 16)];
    if (!config || !request) return nil;
    [request setValue:@YES forKey:@"includeMetadata"];
    [config setValue:@YES forKey:@"requestPlaybackQueue"];
    [config setValue:request forKey:@"playbackQueueRequest"];
    id<QueueAccess> controller = [(id<QueueAccess>)[controllerType alloc] initWithConfiguration:config];
    if (!controller) return nil;
    [controller beginLoadingUpdates];
    NSDictionary *result = nil;
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:1.2];
    while (deadline.timeIntervalSinceNow > 0) {
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        id response = field(controller, @"response");
        id queue = field(response, @"playbackQueue");
        NSArray *items = field(queue, @"contentItems");
        if (![items isKindOfClass:NSArray.class] || items.count < 2) continue;
        id client = field(field(response, @"playerPath"), @"client");
        NSString *bundle = textField(field(client, @"parentApplicationBundleIdentifier"));
        if (!bundle.length) bundle = textField(field(client, @"bundleIdentifier"));
        NSMutableArray *songs = [NSMutableArray array];
        for (id item in items) {
            id meta = field(item, @"metadata");
            NSString *name = textField(field(meta, @"title"));
            NSString *artist = textField(field(meta, @"trackArtistName"));
            if (!artist.length) artist = textField(field(meta, @"artist"));
            [songs addObject:@{@"title":name, @"artist":artist,
                @"current":@([field(meta, @"isCurrentlyPlaying") boolValue])}];
            if (songs.count >= 16) break;
        }
        if ([songs[0][@"title"] length]) {
            result = @{@"bundle":bundle, @"songs":songs};
            break;
        }
    }
    [controller endLoadingUpdates];
    return result;
}

void adapter_queue(void) {
    @autoreleasepool {
        @try {
            NSDictionary *queue = snapshot();
            if (queue) {
                NSData *data = [NSJSONSerialization dataWithJSONObject:queue options:0 error:nil];
                if (data) [NSFileHandle.fileHandleWithStandardOutput writeData:data];
            }
        } @catch (NSException *exception) {
            // Unsupported system version. The UI offers the source app instead.
        }
    }
}
