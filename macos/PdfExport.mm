// Copyright 2026 Yvan Janssens
// SPDX-License-Identifier: Apache-2.0

#import "PdfExport.h"
#import "BookPrintJob.h"
#import "BookSource.h"

#import <AppKit/AppKit.h>
#import <PDFKit/PDFKit.h>

#include <iostream>

namespace {
const char *utf8(NSString *text) {
  return text.UTF8String ?: "";
}
} // namespace

@interface GBPDFExportDelegate : NSObject <NSApplicationDelegate>
@property(nonatomic, strong) NSURL *inputURL;
@property(nonatomic, strong) NSURL *outputURL;
@property(nonatomic, strong) GBBookPrintJob *job;
@property(nonatomic) int exitStatus;
@end

@implementation GBPDFExportDelegate

- (void)finishWithStatus:(int)status {
  self.exitStatus = status;
  // Stop the AppKit event loop after the current WebKit/launch callback.
  // Posting an event also wakes the loop when no reader windows exist.
  dispatch_async(dispatch_get_main_queue(), ^{
    [NSApp stop:nil];
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined
        location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0
        context:nil subtype:0 data1:0 data2:0] atStart:NO];
  });
}

- (void)fail:(NSString *)message {
  std::cerr << "PDF export: " << utf8(message) << std::endl;
  [self finishWithStatus:1];
}

- (void)saveDocument:(PDFDocument *)document {
  if (!document || document.pageCount == 0) {
    [self fail:@"No PDF pages were produced."];
    return;
  }

  // Save beside the final file, then rename only after PDFKit has finished.
  // Never overwrite an existing export, even if another process creates it
  // while this book is being rendered.
  NSFileManager *files = NSFileManager.defaultManager;
  NSURL *temporary = [self.outputURL.URLByDeletingLastPathComponent
      URLByAppendingPathComponent:[NSString stringWithFormat:@".geist-export-%@.pdf",
          NSUUID.UUID.UUIDString]];
  if (![document writeToURL:temporary]) {
    [files removeItemAtURL:temporary error:nullptr];
    [self fail:@"PDFKit could not write the temporary PDF."];
    return;
  }

  PDFDocument *saved = [[PDFDocument alloc] initWithURL:temporary];
  if (!saved || saved.pageCount != document.pageCount) {
    [files removeItemAtURL:temporary error:nullptr];
    [self fail:@"The saved PDF could not be reopened with the expected page count."];
    return;
  }

  saved = nil;
  NSError *error = nil;
  if (![files moveItemAtURL:temporary toURL:self.outputURL error:&error]) {
    [files removeItemAtURL:temporary error:nullptr];
    [self fail:error.localizedDescription ?: @"Could not move the PDF to its destination."];
    return;
  }
  std::cout << "PDF export: " << document.pageCount << " pages written to "
            << utf8(self.outputURL.path) << std::endl;
  [self finishWithStatus:0];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
  (void)notification;
  NSFileManager *files = NSFileManager.defaultManager;
  BOOL isDirectory = NO;
  if (![files fileExistsAtPath:self.inputURL.path isDirectory:&isDirectory] || isDirectory) {
    [self fail:@"The input book does not exist or is a directory."];
    return;
  }
  if ([files fileExistsAtPath:self.outputURL.path]) {
    [self fail:@"The output already exists; refusing to overwrite it."];
    return;
  }
  if (![files fileExistsAtPath:self.outputURL.URLByDeletingLastPathComponent.path
      isDirectory:&isDirectory] || !isDirectory) {
    [self fail:@"The output directory does not exist."];
    return;
  }

  GBBookSource *source = [GBBookSource new];
  source.printMode = YES;
  NSError *error = nil;
  if (![source openURL:self.inputURL error:&error]) {
    [self fail:error.localizedDescription ?: @"Cannot open BOO file."];
    return;
  }
  if (!source.hasBook || !source.contents.count ||
      [source.bookInformation[@"status"] isEqual:@"Bad"]) {
    [self fail:@"The input book has no readable contents."];
    return;
  }
  if ([source.bookInformation[@"status"] isEqual:@"Degraded"]) {
    std::cerr << "PDF export warning: degraded BOO: "
              << utf8(source.bookInformation[@"statusReason"]) << std::endl;
  }

  // A predictable Letter portrait default, independent of saved printer
  // preferences. GBBookPrintJob can still choose landscape for wide topics.
  NSPrintInfo *printInfo = [NSPrintInfo.sharedPrintInfo copy];
  printInfo.orientation = NSPaperOrientationPortrait;
  printInfo.paperSize = NSMakeSize(612, 792);
  self.job = [[GBBookPrintJob alloc] initWithSource:source printInfo:printInfo];
  std::cout << "PDF export: rendering " << utf8(self.inputURL.path) << " ("
            << source.contents.count << " topics; "
            << [source.bookInformation[@"tocTopicCount"] unsignedLongLongValue]
            << " TOC entries, "
            << [source.bookInformation[@"indexedTopicCount"] unsignedLongLongValue]
            << " indexed topics, "
            << [source.bookInformation[@"unlistedTopicCount"] unsignedLongLongValue]
            << " unlisted topics included)" << std::endl;
  [self.job startWithCompletion:^(PDFDocument *document, NSError *printError) {
    if (printError) {
      [self fail:printError.localizedDescription];
      return;
    }
    [self saveDocument:document];
  }];
}
@end

int GBExportPDF(const char *inputPath, const char *outputPath) {
  @autoreleasepool {
    NSString *input = [NSString stringWithUTF8String:inputPath];
    NSString *output = [NSString stringWithUTF8String:outputPath];
    if (!input.length || !output.length) {
      std::cerr << "PDF export: input and output must be nonempty UTF-8 paths." << std::endl;
      return 2;
    }
    NSApplication *app = NSApplication.sharedApplication;
    app.activationPolicy = NSApplicationActivationPolicyAccessory;
    // NSApplication does not own its delegate, so retain it across [app run].
    GBPDFExportDelegate *delegate = [GBPDFExportDelegate new];
    delegate.exitStatus = 1;
    delegate.inputURL = [NSURL fileURLWithPath:input];
    delegate.outputURL = [NSURL fileURLWithPath:output];
    app.delegate = delegate;
    [app run];
    app.delegate = nil;
    return delegate.exitStatus;
  }
}
