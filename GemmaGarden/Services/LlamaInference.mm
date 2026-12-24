#import "LlamaInference.h"

// llama.cpp headers. Run ./build-llama-ios.sh first: it puts llama.cpp next to the project.
#include "llama.h"
#include "mtmd.h"
#include "mtmd-helper.h"
#include "common.h"

#include <string>
#include <vector>

static NSString *const kLlamaErrorDomain = @"com.gemmagarden.llama";

@implementation LlamaInference {
    llama_model *_model;
    llama_context *_ctx;
    mtmd_context *_mtmdCtx;
    const llama_vocab *_vocab;
}

- (void)dealloc {
    [self unloadModel];
}

- (nullable instancetype)initWithModelPath:(NSString *)modelPath
                               mmprojPath:(NSString *)mmprojPath
                                    error:(NSError **)error {
    self = [super init];
    if (!self) return nil;

    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        llama_backend_init();
    });

    // Load the language model
    llama_model_params modelParams = llama_model_default_params();
    modelParams.n_gpu_layers = 99;

    _model = llama_model_load_from_file([modelPath UTF8String], modelParams);
    if (!_model) {
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:1
                userInfo:@{NSLocalizedDescriptionKey:
                    @"Failed to load GGUF model file."}];
        }
        return nil;
    }

    _vocab = llama_model_get_vocab(_model);

    // Create inference context
    llama_context_params ctxParams = llama_context_default_params();
    ctxParams.n_ctx = 1024;     // Minimal context to save RAM on iPhone
    ctxParams.n_batch = 512;    // An image must fit in one batch
    ctxParams.n_ubatch = 512;
    ctxParams.n_threads = 4;

    _ctx = llama_init_from_model(_model, ctxParams);
    if (!_ctx) {
        llama_model_free(_model);
        _model = nullptr;
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:2
                userInfo:@{NSLocalizedDescriptionKey:
                    @"Failed to create llama context."}];
        }
        return nil;
    }

    // Load the multimodal projector (vision encoder)
    mtmd_context_params mtmdParams = mtmd_context_params_default();
    mtmdParams.use_gpu = true;
    mtmdParams.n_threads = 4;
    mtmdParams.print_timings = true;

    _mtmdCtx = mtmd_init_from_file([mmprojPath UTF8String], _model, mtmdParams);
    if (!_mtmdCtx) {
        llama_free(_ctx);
        llama_model_free(_model);
        _ctx = nullptr;
        _model = nullptr;
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:3
                userInfo:@{NSLocalizedDescriptionKey:
                    @"Failed to load mmproj vision encoder."}];
        }
        return nil;
    }

    _isLoaded = YES;
    return self;
}

// MARK: - Image Conversion

- (NSData *)rgbDataFromImage:(UIImage *)image
                       width:(int *)outWidth
                      height:(int *)outHeight {
    CGImageRef cgImage = image.CGImage;
    int w = (int)CGImageGetWidth(cgImage);
    int h = (int)CGImageGetHeight(cgImage);
    *outWidth = w;
    *outHeight = h;

    // Render as RGBA then strip alpha
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    int rgbaBytesPerRow = w * 4;
    NSMutableData *rgbaData = [NSMutableData dataWithLength:h * rgbaBytesPerRow];

    CGContextRef ctx = CGBitmapContextCreate(
        rgbaData.mutableBytes, w, h, 8, rgbaBytesPerRow, colorSpace,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault
    );
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), cgImage);
    CGContextRelease(ctx);
    CGColorSpaceRelease(colorSpace);

    // Strip alpha: RGBA → RGB
    const uint8_t *rgba = (const uint8_t *)rgbaData.bytes;
    int rgbLen = w * h * 3;
    NSMutableData *rgbData = [NSMutableData dataWithLength:rgbLen];
    uint8_t *rgb = (uint8_t *)rgbData.mutableBytes;

    for (int i = 0, j = 0; i < w * h; i++, j += 3) {
        rgb[j]     = rgba[i * 4];
        rgb[j + 1] = rgba[i * 4 + 1];
        rgb[j + 2] = rgba[i * 4 + 2];
    }

    return rgbData;
}

// MARK: - Multimodal Inference

- (nullable NSString *)generateResponseWithImage:(UIImage *)image
                                          prompt:(NSString *)prompt
                                       maxTokens:(int)maxTokens
                                     temperature:(float)temperature
                                            topK:(int)topK
                                           error:(NSError **)error {
    if (!_isLoaded) {
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:10
                userInfo:@{NSLocalizedDescriptionKey: @"Model not loaded."}];
        }
        return nil;
    }

    // 1. Convert UIImage to raw RGB pixels
    int imgW = 0, imgH = 0;
    NSData *rgbData = [self rgbDataFromImage:image width:&imgW height:&imgH];
    if (!rgbData || rgbData.length == 0) {
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:11
                userInfo:@{NSLocalizedDescriptionKey: @"Image conversion failed."}];
        }
        return nil;
    }

    // 2. Create mtmd bitmap (API takes 3 args: width, height, data)
    mtmd_bitmap *bitmap = mtmd_bitmap_init(
        imgW, imgH,
        (const unsigned char *)rgbData.bytes
    );
    if (!bitmap) {
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:12
                userInfo:@{NSLocalizedDescriptionKey: @"Failed to create bitmap."}];
        }
        return nil;
    }

    // 3. Build prompt with image marker
    const char *marker = mtmd_default_marker();
    std::string fullPrompt = std::string(marker) + "\n" +
                             std::string([prompt UTF8String]);

    mtmd_input_text inputText;
    inputText.text = fullPrompt.c_str();
    inputText.add_special = true;
    inputText.parse_special = true;

    // 4. Tokenize text + image
    mtmd_input_chunks *chunks = mtmd_input_chunks_init();
    const mtmd_bitmap *bitmapPtrs[] = { bitmap };

    int32_t tokenizeResult = mtmd_tokenize(
        _mtmdCtx, chunks, &inputText, bitmapPtrs, 1
    );

    mtmd_bitmap_free(bitmap);

    if (tokenizeResult != 0) {
        mtmd_input_chunks_free(chunks);
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:13
                userInfo:@{NSLocalizedDescriptionKey: @"Tokenization failed."}];
        }
        return nil;
    }

    // 5. Clear context for fresh generation
    llama_memory_clear(llama_get_memory(_ctx), true);

    // 6. Evaluate all chunks using the helper (handles CLIP + text automatically)
    int32_t nPast = 0;

    int evalResult = mtmd_helper_eval_chunks(
        _mtmdCtx, _ctx, chunks,
        /*n_past=*/nPast,
        /*seq_id=*/0,
        /*n_batch=*/(int32_t)llama_n_batch(_ctx),
        /*logits_last=*/true,
        &nPast
    );

    mtmd_input_chunks_free(chunks);

    if (evalResult != 0) {
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:14
                userInfo:@{NSLocalizedDescriptionKey: @"Chunk evaluation failed."}];
        }
        return nil;
    }

    // 7. Generate response
    return [self decodeTokensFromPosition:nPast
                                maxTokens:maxTokens
                              temperature:temperature
                                     topK:topK
                                    error:error];
}

// MARK: - Text-Only Inference

- (nullable NSString *)generateResponseWithPrompt:(NSString *)prompt
                                        maxTokens:(int)maxTokens
                                      temperature:(float)temperature
                                             topK:(int)topK
                                            error:(NSError **)error {
    if (!_isLoaded) {
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:10
                userInfo:@{NSLocalizedDescriptionKey: @"Model not loaded."}];
        }
        return nil;
    }

    std::string promptStr([prompt UTF8String]);
    std::vector<llama_token> tokens(promptStr.size() + 64);
    int nTokens = llama_tokenize(
        _vocab, promptStr.c_str(), (int)promptStr.size(),
        tokens.data(), (int)tokens.size(), true, true
    );
    if (nTokens < 0) {
        tokens.resize(-nTokens);
        nTokens = llama_tokenize(
            _vocab, promptStr.c_str(), (int)promptStr.size(),
            tokens.data(), (int)tokens.size(), true, true
        );
    }
    tokens.resize(nTokens);

    llama_memory_clear(llama_get_memory(_ctx), true);

    llama_batch batch = llama_batch_init(512, 0, 1);
    for (int i = 0; i < nTokens; i++) {
        common_batch_add(batch, tokens[i], i, {0}, (i == nTokens - 1));
    }
    if (llama_decode(_ctx, batch) != 0) {
        llama_batch_free(batch);
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:15
                userInfo:@{NSLocalizedDescriptionKey: @"Prompt evaluation failed."}];
        }
        return nil;
    }
    llama_batch_free(batch);

    return [self decodeTokensFromPosition:nTokens
                                maxTokens:maxTokens
                              temperature:temperature
                                     topK:topK
                                    error:error];
}

// MARK: - Token Decoding

- (nullable NSString *)decodeTokensFromPosition:(int)nPast
                                      maxTokens:(int)maxTokens
                                    temperature:(float)temperature
                                           topK:(int)topK
                                          error:(NSError **)error {
    std::string result;
    llama_batch batch = llama_batch_init(1, 0, 1);

    llama_sampler *smpl = llama_sampler_chain_init(
        llama_sampler_chain_default_params()
    );
    llama_sampler_chain_add(smpl, llama_sampler_init_top_k(topK));
    llama_sampler_chain_add(smpl, llama_sampler_init_temp(temperature));
    llama_sampler_chain_add(smpl, llama_sampler_init_dist(0));

    for (int i = 0; i < maxTokens; i++) {
        llama_token tokenId = llama_sampler_sample(smpl, _ctx, -1);

        if (llama_vocab_is_eog(_vocab, tokenId)) {
            break;
        }

        char buf[256];
        int len = llama_token_to_piece(_vocab, tokenId, buf, sizeof(buf), 0, true);
        if (len > 0) {
            result.append(buf, len);
        }

        common_batch_clear(batch);
        common_batch_add(batch, tokenId, nPast++, {0}, true);

        if (llama_decode(_ctx, batch) != 0) {
            break;
        }
    }

    llama_sampler_free(smpl);
    llama_batch_free(batch);

    if (result.empty()) {
        if (error) {
            *error = [NSError errorWithDomain:kLlamaErrorDomain code:16
                userInfo:@{NSLocalizedDescriptionKey: @"Empty response."}];
        }
        return nil;
    }

    return [NSString stringWithUTF8String:result.c_str()];
}

// MARK: - Cleanup

- (void)unloadModel {
    if (_mtmdCtx) { mtmd_free(_mtmdCtx); _mtmdCtx = nullptr; }
    if (_ctx) { llama_free(_ctx); _ctx = nullptr; }
    if (_model) { llama_model_free(_model); _model = nullptr; }
    _isLoaded = NO;
}

@end
