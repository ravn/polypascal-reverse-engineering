/* Native macOS pointer driver for blind Ghidra GUI automation.
 * Posts real HID-level mouse events via CoreGraphics (CGEventPost with
 * kCGHIDEventTap), unlike the Xvfb + XTest stack in the Docker
 * container, where button events never reached the AWT windows.
 * Coordinates are in display POINTS (logical pixels), matching
 * screencapture / CGEventGetLocation. On a Retina display, divide
 * screenshot pixel coordinates by the display scale (usually 2).
 *
 * Usage:
 *   click <x> <y> [count] [button]   click at point (button 1=left, 2=right)
 *   move  <x> <y>                    warp pointer only
 *   pos                                print current pointer position
 *
 * Build: clang -framework CoreGraphics -o work/ghidra-mac/bin/click tools/mac/click.c
 * Requires Accessibility permission for the calling terminal/process.
 */
#include <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static void do_click(int x, int y, int count, int button) {
    CGPoint pt = CGPointMake(x, y);
    CGWarpMouseCursorPosition(pt);
    usleep(100000);
    CGEventType down = (button == 2) ? kCGEventRightMouseDown : kCGEventLeftMouseDown;
    CGEventType up   = (button == 2) ? kCGEventRightMouseUp   : kCGEventLeftMouseUp;
    CGMouseButton b  = (button == 2) ? kCGMouseButtonRight    : kCGMouseButtonLeft;
    for (int i = 0; i < count; i++) {
        CGEventRef d = CGEventCreateMouseEvent(NULL, down, pt, b);
        CGEventRef u = CGEventCreateMouseEvent(NULL, up, pt, b);
        CGEventPost(kCGHIDEventTap, d);
        CGEventPost(kCGHIDEventTap, u);
        CFRelease(d);
        CFRelease(u);
        usleep(120000);
    }
}

int main(int argc, char **argv) {
    if (argc >= 2 && !strcmp(argv[1], "pos")) {
        CGEventRef e = CGEventCreate(NULL);
        CGPoint p = CGEventGetLocation(e);
        CFRelease(e);
        printf("%d %d\n", (int)p.x, (int)p.y);
        return 0;
    }
    if (argc >= 4 && !strcmp(argv[1], "click")) {
        int count  = (argc >= 5) ? atoi(argv[4]) : 1;
        int button = (argc >= 6) ? atoi(argv[5]) : 1;
        do_click(atoi(argv[2]), atoi(argv[3]), count, button);
        return 0;
    }
    if (argc >= 4 && !strcmp(argv[1], "move")) {
        CGWarpMouseCursorPosition(CGPointMake(atoi(argv[2]), atoi(argv[3])));
        return 0;
    }
    fprintf(stderr, "usage: click <x> <y> [count] [button] | move <x> <y> | pos\n");
    return 1;
}
