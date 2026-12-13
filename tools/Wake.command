#!/bin/bash
set -eu
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 077
tmp=$(mktemp -d -t tm2117wake)
out="$HOME/Desktop/TM2117-Wake-$(date +%Y%m%d-%H%M%S).txt"
if ! touch "$out" 2>/dev/null; then out="$HOME/TM2117-Wake-$(date +%Y%m%d-%H%M%S).txt"; fi
echo "报告保存在 $out"
{
sw_vers
sysctl kern.bootargs
pmset -g custom
pmset -g log | grep -E 'Entering Sleep|Wake from|DarkWake from|Wake reason|Sleep Failure|Wake Failure' | tail -25
} >"$out" 2>&1
cat > "$tmp/wake.m" <<'OBJC'
#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <unistd.h>
#import <math.h>
static CGDirectDisplayID screen;
static CGDisplayModeRef original,other;
static BOOL pending=NO;
static void note(NSString *s) {
    printf("%s %s\n", NSDate.date.description.UTF8String,s.UTF8String); fflush(stdout);
}
static void wake(NSNotification *event) {
    note(event.name);
    if (pending) return;
    pending=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3*NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        uint32_t n=0;
        CGGetActiveDisplayList(0,NULL,&n);
        if (n!=1 || !CGDisplayIsActive(screen) || CGMainDisplayID()!=screen) {
            note(@"内屏尚未激活或显示器数量变化，跳过切换。"); exit(2);
        }
        note(@"系统已响应，尝试刷新内屏。");
        CGError a=CGDisplaySetDisplayMode(screen,other,NULL);
        note([NSString stringWithFormat:@"temporary mode result %d",a]);
        usleep(1200000);
        CGError b=CGDisplaySetDisplayMode(screen,original,NULL);
        if (b) { sleep(1); b=CGDisplaySetDisplayMode(screen,original,NULL); }
        note([NSString stringWithFormat:@"restore result %d",b]);
        if (b) { CGRestorePermanentDisplayConfiguration(); note(@"已请求恢复已保存的显示设置。"); }
        note(@"本次测试结束。"); exit(a || b ? 1 : 0);
    });
}
int main(void) {
 @autoreleasepool {
    screen=CGMainDisplayID();
    original=CGDisplayCopyDisplayMode(screen);
    if (!original || !CGDisplayIsBuiltin(screen)) { note(@"找不到内屏。"); return 1; }
    __attribute__((objc_precise_lifetime)) NSArray *modes=CFBridgingRelease(CGDisplayCopyAllDisplayModes(screen,NULL));
    double w=CGDisplayModeGetWidth(original),h=CGDisplayModeGetHeight(original),best=1e9;
    for (id obj in modes) {
        CGDisplayModeRef m=(__bridge CGDisplayModeRef)obj;
        double x=CGDisplayModeGetWidth(m),y=CGDisplayModeGetHeight(m);
        if (!CGDisplayModeIsUsableForDesktopGUI(m) || x==w || x<1024 || y<640 ||
            fabs(x/y-w/h)>0.015 || fabs(CGDisplayModeGetRefreshRate(m)-CGDisplayModeGetRefreshRate(original))>1) continue;
        if (fabs(x-w)<best) { other=m; best=fabs(x-w); }
    }
    if (!other) { note(@"没有合适的备用显示模式，未做更改。"); return 2; }

    note([NSString stringWithFormat:@"%.0fx%.0f -> %zux%zu -> %.0fx%.0f",w,h,CGDisplayModeGetWidth(other),CGDisplayModeGetHeight(other),w,h]);
    NSNotificationCenter *nc=NSWorkspace.sharedWorkspace.notificationCenter;
    for (NSString *name in @[NSWorkspaceDidWakeNotification,NSWorkspaceScreensDidWakeNotification])
        [nc addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *event){wake(event);}];
    note(@"已就绪。请保存工作，点苹果菜单的睡眠，等 30 秒再唤醒。按 Control+C 可在睡眠前取消。");
    [NSRunLoop.mainRunLoop run];
 }
 return 0;
}
OBJC
xcrun clang -fobjc-arc -fblocks -framework AppKit -framework CoreGraphics "$tmp/wake.m" -o "$tmp/wake"
"$tmp/wake" 2>&1 | tee -a "$out"
