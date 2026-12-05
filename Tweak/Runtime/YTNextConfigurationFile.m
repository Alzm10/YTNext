#import "YTNextConfigurationFile.h"
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

static NSData *ReadBoundedFile(NSURL *url, NSUInteger maximumBytes) {
    const char *path = url.isFileURL ? url.fileSystemRepresentation : NULL;
    if (path == NULL) return nil;
    int descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (descriptor < 0) return nil;
    struct stat state;
    if (fstat(descriptor, &state) != 0 || !S_ISREG(state.st_mode) || state.st_size <= 0 ||
        (uint64_t)state.st_size > maximumBytes) {
        close(descriptor);
        return nil;
    }
    NSUInteger length = (NSUInteger)state.st_size;
    NSFileHandle *file = [[NSFileHandle alloc] initWithFileDescriptor:descriptor closeOnDealloc:YES];
    NSData *data = [file readDataUpToLength:length + 1 error:nil];
    return [file closeAndReturnError:nil] && data.length == length ? data : nil;
}

NSData *YTNextReadConfigurationFile(NSURL *url, NSUInteger maximumBytes) {
    if (!url.isFileURL || maximumBytes == 0 || maximumBytes == NSUIntegerMax) return nil;
    BOOL scoped = [url startAccessingSecurityScopedResource];
    __block NSData *data = nil;
    NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
    [coordinator coordinateReadingItemAtURL:url options:0 error:nil byAccessor:^(NSURL *copy) {
        data = ReadBoundedFile(copy, maximumBytes);
    }];
    if (scoped) [url stopAccessingSecurityScopedResource];
    return data;
}
