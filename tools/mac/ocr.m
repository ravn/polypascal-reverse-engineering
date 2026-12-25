/* Native macOS OCR via the Vision framework - replaces tesseract in
 * the Docker/Xvfb stack. Prints one line per recognized text block:
 *   text<TAB>x<TAB>y<TAB>w<TAB>h
 * Coordinates are PIXELS in the image, origin top-left (matching
 * tesseract - tsv field layout after the conf column, so existing
 * awk recipes that read fields 7-10 for left/top/width/height can
 * be adapted by using fields 2-5 here). Divide by the display scale
 * (Retina: 2) before passing coordinates to tools/mac/click.
 *
 * Build: clang -fobjc-arc -framework Vision -framework AppKit \
 *          -framework Foundation -o work/ghidra-mac/bin/ocr tools/mac/ocr.m
 */
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import <Vision/Vision.h>

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) {
            fprintf(stderr, "usage: ocr <image.png>\n");
            return 1;
        }
        NSImage *img = [[NSImage alloc] initWithContentsOfFile:[NSString stringWithUTF8String:argv[1]]];
        if (!img) {
            fprintf(stderr, "cannot load image: %s\n", argv[1]);
            return 1;
        }
        CGImageRef cg = [img CGImageForProposedRect:NULL context:NULL hints:nil];
        double W = CGImageGetWidth(cg);
        double H = CGImageGetHeight(cg);

        __block NSArray<VNRecognizedTextObservation *> *results = nil;
        VNRecognizeTextRequest *req = [[VNRecognizeTextRequest alloc]
            initWithCompletionHandler:^(VNRequest *request, NSError *error) {
                results = [request results];
            }];
        req.recognitionLevel = VNRequestTextRecognitionLevelAccurate;
        req.usesLanguageCorrection = YES;

        VNImageRequestHandler *handler = [[VNImageRequestHandler alloc] initWithCGImage:cg options:@{}];
        NSError *err = nil;
        [handler performRequests:@[req] error:&err];
        if (err) {
            fprintf(stderr, "OCR error: %s\n", [[err localizedDescription] UTF8String]);
            return 1;
        }
        for (VNRecognizedTextObservation *obs in results) {
            VNRecognizedText *cand = [[obs topCandidates:1] firstObject];
            if (!cand) continue;
            CGRect bb = obs.boundingBox;  /* normalized, origin bottom-left */
            double x = bb.origin.x * W;
            double y = (1.0 - (bb.origin.y + bb.size.height)) * H;
            double w = bb.size.width * W;
            double h = bb.size.height * H;
            NSString *t = [cand.string stringByReplacingOccurrencesOfString:@"\t" withString:@" "];
            printf("%s\t%ld\t%ld\t%ld\t%ld\n", [t UTF8String],
                   (long)x, (long)y, (long)w, (long)h);
        }
        return 0;
    }
}
