#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface Engine : NSObject
@property(nonatomic,readonly) UIView *surface;
@property(nonatomic,readonly) BOOL playing, failed, ended, seekable, decoded;
@property(nonatomic,readonly) double seconds, duration;
@property(nonatomic,readonly) NSArray<NSString *> *voices, *captions;
@property(nonatomic) NSInteger audio, subtitle, offset;
@property(nonatomic) float speed;
- (void)open:(NSURL *)url options:(NSArray<NSString *> *)options;
- (void)seek:(double)seconds;
- (BOOL)attach:(NSURL *)file;
- (void)play;
- (void)pause;
- (void)stop;
@end
NS_ASSUME_NONNULL_END
