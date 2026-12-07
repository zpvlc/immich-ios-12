#import "Icons.h"

@implementation Icons


static void CGContextStrokeArc(CGContextRef c, CGPoint center, CGFloat radius, CGFloat startAngle, CGFloat endAngle, int clockwise) {
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathAddArc(path, NULL, center.x, center.y, radius, startAngle, endAngle, clockwise);
    CGContextAddPath(c, path);
    CGContextStrokePath(c);
    CGPathRelease(path);
}

static UIImage *TemplateImage(CGSize size, void (^draw)(CGContextRef, CGRect)) {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(ctx, [UIColor blackColor].CGColor);
    CGContextSetFillColorWithColor(ctx, [UIColor blackColor].CGColor);
    CGContextSetLineWidth(ctx, 1.6);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    draw(ctx, CGRectMake(0, 0, size.width, size.height));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

+ (UIImage *)photosIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 5, 19, 15) cornerRadius:2.2];
        [p stroke];
        CGContextFillEllipseInRect(c, CGRectMake(6.2, 8.2, 3.4, 3.4));
        UIBezierPath *m = [UIBezierPath bezierPath];
        [m moveToPoint:CGPointMake(4.5, 19)];
        [m addLineToPoint:CGPointMake(10, 12.6)];
        [m addLineToPoint:CGPointMake(13.2, 16)];
        [m addLineToPoint:CGPointMake(16.2, 12.1)];
        [m addLineToPoint:CGPointMake(20.5, 19)];
        [m stroke];
    });
}
+ (UIImage *)uploadIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *tray = [UIBezierPath bezierPath];
        [tray moveToPoint:CGPointMake(4.5, 15)];
        [tray addLineToPoint:CGPointMake(4.5, 20)];
        [tray addLineToPoint:CGPointMake(20.5, 20)];
        [tray addLineToPoint:CGPointMake(20.5, 15)];
        [tray stroke];
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(12.5, 17)];
        [arrow addLineToPoint:CGPointMake(12.5, 4.5)];
        [arrow stroke];
        UIBezierPath *head = [UIBezierPath bezierPath];
        [head moveToPoint:CGPointMake(7.5, 9.5)];
        [head addLineToPoint:CGPointMake(12.5, 4.5)];
        [head addLineToPoint:CGPointMake(17.5, 9.5)];
        [head stroke];
    });
}
+ (UIImage *)settingsIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        CGFloat ys[3] = {7, 12.5, 18};
        CGFloat xs[3] = {9, 16, 11};
        for (int i = 0; i < 3; i++) {
            UIBezierPath *line = [UIBezierPath bezierPath];
            [line moveToPoint:CGPointMake(3.5, ys[i])];
            [line addLineToPoint:CGPointMake(21.5, ys[i])];
            [line stroke];
            CGContextSetFillColorWithColor(c, [UIColor whiteColor].CGColor);
            CGContextFillEllipseInRect(c, CGRectMake(xs[i]-2.4, ys[i]-2.4, 4.8, 4.8));
            CGContextSetStrokeColorWithColor(c, [UIColor blackColor].CGColor);
            CGContextStrokeEllipseInRect(c, CGRectMake(xs[i]-2.4, ys[i]-2.4, 4.8, 4.8));
        }
    });
}
+ (UIImage *)chevronLeft {
    return TemplateImage(CGSizeMake(12, 20), ^(CGContextRef c, CGRect r) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(10, 2)];
        [p addLineToPoint:CGPointMake(2, 10)];
        [p addLineToPoint:CGPointMake(10, 18)];
        [p stroke];
    });
}
+ (UIImage *)chevronRight {
    return TemplateImage(CGSizeMake(12, 20), ^(CGContextRef c, CGRect r) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(2, 2)];
        [p addLineToPoint:CGPointMake(10, 10)];
        [p addLineToPoint:CGPointMake(2, 18)];
        [p stroke];
    });
}
+ (UIImage *)downloadIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *tray = [UIBezierPath bezierPath];
        [tray moveToPoint:CGPointMake(4.5, 16)];
        [tray addLineToPoint:CGPointMake(4.5, 20)];
        [tray addLineToPoint:CGPointMake(20.5, 20)];
        [tray addLineToPoint:CGPointMake(20.5, 16)];
        [tray stroke];
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(12.5, 4.5)];
        [arrow addLineToPoint:CGPointMake(12.5, 15)];
        [arrow stroke];
        UIBezierPath *head = [UIBezierPath bezierPath];
        [head moveToPoint:CGPointMake(7.5, 10)];
        [head addLineToPoint:CGPointMake(12.5, 15)];
        [head addLineToPoint:CGPointMake(17.5, 10)];
        [head stroke];
    });
}
+ (UIImage *)trashIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *lid = [UIBezierPath bezierPath];
        [lid moveToPoint:CGPointMake(4.5, 7)];
        [lid addLineToPoint:CGPointMake(20.5, 7)];
        [lid moveToPoint:CGPointMake(9.5, 7)];
        [lid addLineToPoint:CGPointMake(9.5, 4.5)];
        [lid addLineToPoint:CGPointMake(15.5, 4.5)];
        [lid addLineToPoint:CGPointMake(15.5, 7)];
        [lid stroke];
        UIBezierPath *body = [UIBezierPath bezierPath];
        [body moveToPoint:CGPointMake(6.5, 9)];
        [body addLineToPoint:CGPointMake(7.6, 20.5)];
        [body addLineToPoint:CGPointMake(17.4, 20.5)];
        [body addLineToPoint:CGPointMake(18.5, 9)];
        [body stroke];
        UIBezierPath *l1 = [UIBezierPath bezierPath];
        [l1 moveToPoint:CGPointMake(10.5, 12)]; [l1 addLineToPoint:CGPointMake(10.9, 18)];
        [l1 moveToPoint:CGPointMake(14.5, 12)]; [l1 addLineToPoint:CGPointMake(14.1, 18)];
        [l1 stroke];
    });
}
+ (UIImage *)heartFillIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(12.5, 20.5)];
        [p addCurveToPoint:CGPointMake(4, 11.5) controlPoint1:CGPointMake(7, 17.5) controlPoint2:CGPointMake(4, 14.5)];
        [p addCurveToPoint:CGPointMake(9.2, 6.5) controlPoint1:CGPointMake(4, 8.4) controlPoint2:CGPointMake(6.4, 6.5)];
        [p addCurveToPoint:CGPointMake(12.5, 8.9) controlPoint1:CGPointMake(10.8, 6.5) controlPoint2:CGPointMake(12.5, 7.6)];
        [p addCurveToPoint:CGPointMake(15.8, 6.5) controlPoint1:CGPointMake(12.5, 7.6) controlPoint2:CGPointMake(14.2, 6.5)];
        [p addCurveToPoint:CGPointMake(21, 11.5) controlPoint1:CGPointMake(18.6, 6.5) controlPoint2:CGPointMake(21, 8.4)];
        [p addCurveToPoint:CGPointMake(12.5, 20.5) controlPoint1:CGPointMake(21, 14.5) controlPoint2:CGPointMake(18, 17.5)];
        [p closePath];
        [p fill];
    });
}
+ (UIImage *)heartIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(12.5, 20.5)];
        [p addCurveToPoint:CGPointMake(4, 11.5) controlPoint1:CGPointMake(7, 17.5) controlPoint2:CGPointMake(4, 14.5)];
        [p addCurveToPoint:CGPointMake(9.2, 6.5) controlPoint1:CGPointMake(4, 8.4) controlPoint2:CGPointMake(6.4, 6.5)];
        [p addCurveToPoint:CGPointMake(12.5, 8.9) controlPoint1:CGPointMake(10.8, 6.5) controlPoint2:CGPointMake(12.5, 7.6)];
        [p addCurveToPoint:CGPointMake(15.8, 6.5) controlPoint1:CGPointMake(12.5, 7.6) controlPoint2:CGPointMake(14.2, 6.5)];
        [p addCurveToPoint:CGPointMake(21, 11.5) controlPoint1:CGPointMake(18.6, 6.5) controlPoint2:CGPointMake(21, 8.4)];
        [p addCurveToPoint:CGPointMake(12.5, 20.5) controlPoint1:CGPointMake(21, 14.5) controlPoint2:CGPointMake(18, 17.5)];
        [p stroke];
    });
}
+ (UIImage *)shareIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *box = [UIBezierPath bezierPath];
        [box moveToPoint:CGPointMake(4.5, 12)];
        [box addLineToPoint:CGPointMake(4.5, 20.5)];
        [box addLineToPoint:CGPointMake(20.5, 20.5)];
        [box addLineToPoint:CGPointMake(20.5, 12)];
        [box stroke];
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(12.5, 15)];
        [arrow addLineToPoint:CGPointMake(12.5, 4.5)];
        [arrow stroke];
        UIBezierPath *head = [UIBezierPath bezierPath];
        [head moveToPoint:CGPointMake(7.5, 9)];
        [head addLineToPoint:CGPointMake(12.5, 4.5)];
        [head addLineToPoint:CGPointMake(17.5, 9)];
        [head stroke];
    });
}
+ (UIImage *)infoIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 19, 19)];
        [circle stroke];
        CGContextFillEllipseInRect(c, CGRectMake(11.4, 7, 2.2, 2.2));
        UIBezierPath *stem = [UIBezierPath bezierPath];
        [stem moveToPoint:CGPointMake(12.5, 11)];
        [stem addLineToPoint:CGPointMake(12.5, 18)];
        [stem stroke];
    });
}
+ (UIImage *)syncIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        CGContextStrokeArc(c, CGPointMake(12.5, 12.5), 8.0, -2.6, -0.3, 0);
        CGContextStrokeArc(c, CGPointMake(12.5, 12.5), 8.0, 0.5, 2.8, 0);
        UIBezierPath *a1 = [UIBezierPath bezierPath];
        [a1 moveToPoint:CGPointMake(18.2, 6.4)]; [a1 addLineToPoint:CGPointMake(20.6, 8.4)]; [a1 addLineToPoint:CGPointMake(18.0, 10.2)];
        [a1 stroke];
        UIBezierPath *a2 = [UIBezierPath bezierPath];
        [a2 moveToPoint:CGPointMake(6.8, 18.6)]; [a2 addLineToPoint:CGPointMake(4.4, 16.6)]; [a2 addLineToPoint:CGPointMake(7.0, 14.8)];
        [a2 stroke];
    });
}
+ (UIImage *)searchIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(4, 4, 13, 13)];
        [circle stroke];
        UIBezierPath *line = [UIBezierPath bezierPath];
        [line moveToPoint:CGPointMake(15.5, 15.5)];
        [line addLineToPoint:CGPointMake(20.5, 20.5)];
        [line stroke];
    });
}
+ (UIImage *)folderIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(3.5, 19.5)];
        [p addLineToPoint:CGPointMake(3.5, 6.5)];
        [p addLineToPoint:CGPointMake(10, 6.5)];
        [p addLineToPoint:CGPointMake(12, 9)];
        [p addLineToPoint:CGPointMake(21.5, 9)];
        [p addLineToPoint:CGPointMake(21.5, 19.5)];
        [p closePath];
        [p stroke];
    });
}
+ (UIImage *)archiveIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3.5, 4.5, 18, 5) cornerRadius:1.5];
        [box stroke];
        UIBezierPath *body = [UIBezierPath bezierPath];
        [body moveToPoint:CGPointMake(5.5, 9.5)];
        [body addLineToPoint:CGPointMake(5.5, 20)];
        [body addLineToPoint:CGPointMake(19.5, 20)];
        [body addLineToPoint:CGPointMake(19.5, 9.5)];
        [body stroke];
        UIBezierPath *slot = [UIBezierPath bezierPath];
        [slot moveToPoint:CGPointMake(9.5, 13)];
        [slot addLineToPoint:CGPointMake(15.5, 13)];
        [slot stroke];
    });
}
+ (UIImage *)libraryIcon {
    return TemplateImage(CGSizeMake(25, 25), ^(CGContextRef c, CGRect r) {
        for (int i = 0; i < 3; i++) {
            UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 4 + i * 6, 17, 4.4) cornerRadius:1];
            [p stroke];
        }
    });
}
@end