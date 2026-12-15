#import "Engine.h"
#import <MobileVLCKit/MobileVLCKit.h>
@implementation Engine {
    VLCMediaPlayer *_player;
}
- (instancetype)init {
    if ((self = [super init])) {
        _surface = [[UIView alloc] init];
        _surface.backgroundColor = UIColor.blackColor;
        _player = [[VLCMediaPlayer alloc] init];
    }
    return self;
}
- (void)open:(NSURL *)url options:(NSArray<NSString *> *)options {
    _player.drawable = self.surface;
    VLCMedia *media = [[VLCMedia alloc] initWithURL:url];
    for (NSString *option in options) [media addOption:option];
    _player.media = media;
    [_player play];
}
- (void)stop { [_player stop]; _player.drawable = nil; }
- (void)play { [_player play]; }
- (void)pause { if (_player.playing) [_player pause]; }
- (BOOL)playing { return _player.playing; }
- (BOOL)decoded { return _player.videoSize.width > 0; }
- (BOOL)ended { return _player.state == VLCMediaPlayerStateEnded; }
- (BOOL)failed { return _player.state == VLCMediaPlayerStateError; }
- (BOOL)seekable { return _player.seekable; }
- (double)seconds { return MAX(0,_player.time.intValue) / 1000.0; }
- (double)duration { return MAX(0,_player.media.length.intValue) / 1000.0; }
- (void)seek:(double)value { if (_player.seekable) _player.time = [VLCTime timeWithInt:(int)(value*1000)]; }
- (NSArray *)voices { return _player.audioTrackNames ?: @[]; }
- (NSArray *)captions { return _player.videoSubTitlesNames ?: @[]; }
- (NSInteger)audio { return [_player.audioTrackIndexes indexOfObject:@(_player.currentAudioTrackIndex)]; }
- (NSInteger)subtitle { return [_player.videoSubTitlesIndexes indexOfObject:@(_player.currentVideoSubTitleIndex)]; }
- (void)setAudio:(NSInteger)i {
    NSArray *ids = _player.audioTrackIndexes;
    if (i >= 0 && i < ids.count) _player.currentAudioTrackIndex = [ids[i] intValue];
}
- (void)setSubtitle:(NSInteger)i {
    NSArray *ids = _player.videoSubTitlesIndexes;
    if (i >= 0 && i < ids.count) _player.currentVideoSubTitleIndex = [ids[i] intValue];
}
- (BOOL)attach:(NSURL *)file { return [_player addPlaybackSlave:file type:VLCMediaPlaybackSlaveTypeSubtitle enforce:YES] == 0; }
- (float)speed { return _player.rate; }
- (void)setSpeed:(float)speed { _player.rate = speed; }
- (NSInteger)offset { return _player.currentVideoSubTitleDelay / 1000; }
- (void)setOffset:(NSInteger)value { _player.currentVideoSubTitleDelay = value * 1000; }
@end
