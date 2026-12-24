#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Objective-C bridge to llama.cpp's multimodal inference engine.
/// Loads a GGUF language model + mmproj (vision encoder) and runs
/// image+text inference entirely on-device using Metal GPU.
@interface LlamaInference : NSObject

/// Whether the model is loaded and ready for inference.
@property (nonatomic, readonly) BOOL isLoaded;

/// Initialize with paths to the GGUF model and mmproj files.
/// @param modelPath Path to the main Gemma 4 E4B GGUF file.
/// @param mmprojPath Path to the multimodal projector GGUF file.
/// @param error On failure, contains a description of what went wrong.
- (nullable instancetype)initWithModelPath:(NSString *)modelPath
                               mmprojPath:(NSString *)mmprojPath
                                    error:(NSError **)error;

/// Run multimodal inference: analyze an image with a text prompt.
/// @param image The plant photo to analyze (will be converted to RGB pixels).
/// @param prompt The text prompt (system + user instructions).
/// @param maxTokens Maximum tokens to generate (default 2048).
/// @param temperature Sampling temperature (0.2 for factual output).
/// @param topK Top-K sampling (40 for deterministic output).
/// @param error On failure, contains the error description.
/// @return The model's text response (JSON with plant analysis).
- (nullable NSString *)generateResponseWithImage:(UIImage *)image
                                          prompt:(NSString *)prompt
                                       maxTokens:(int)maxTokens
                                     temperature:(float)temperature
                                            topK:(int)topK
                                           error:(NSError **)error;

/// Run text-only inference (no image).
- (nullable NSString *)generateResponseWithPrompt:(NSString *)prompt
                                        maxTokens:(int)maxTokens
                                      temperature:(float)temperature
                                             topK:(int)topK
                                            error:(NSError **)error;

/// Release all model resources.
- (void)unloadModel;

@end

NS_ASSUME_NONNULL_END
