#include <jni.h>
#include <string>
#include <vector>
#include <android/log.h>
#include "cactus.h"

#define TAG "LocaLLMCactus"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, TAG, __VA_ARGS__)

// Strictly on-demand buffer allocation — zero static global inference buffers.
extern "C" {

JNIEXPORT jint JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeLoadModel(
    JNIEnv* env, jclass clazz, jbyteArray model_bytes) {
    jsize len = env->GetArrayLength(model_bytes);
    jbyte* bytes = env->GetByteArrayElements(model_bytes, nullptr);
    int rc = cactus_load(reinterpret_cast<const unsigned char*>(bytes), static_cast<unsigned long long>(len));
    env->ReleaseByteArrayElements(model_bytes, bytes, JNI_ABORT);
    return rc;
}

JNIEXPORT jint JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeModelsMask(
    JNIEnv* env, jclass clazz) {
    return cactus_models();
}

JNIEXPORT jstring JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeLastError(
    JNIEnv* env, jclass clazz) {
    const char* err = cactus_last_error();
    return env->NewStringUTF(err ? err : "");
}

JNIEXPORT jint JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeInitNeedle(
    JNIEnv* env, jclass clazz, jstring system_prompt, jstring tools_json) {
    const char* sys = env->GetStringUTFChars(system_prompt, nullptr);
    const char* tools = env->GetStringUTFChars(tools_json, nullptr);
    int rc = cactus_init(sys, tools, nullptr);
    env->ReleaseStringUTFChars(system_prompt, sys);
    env->ReleaseStringUTFChars(tools_json, tools);
    return rc;
}

JNIEXPORT jstring JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeCompleteNeedle(
    JNIEnv* env, jclass clazz, jstring query, jint max_tokens) {
    const char* q = env->GetStringUTFChars(query, nullptr);
    std::vector<char> buf(65536, 0);
    int rc = cactus_complete(q, nullptr, 0, max_tokens, buf.data(), static_cast<int>(buf.size()));
    env->ReleaseStringUTFChars(query, q);

    if (rc < 0) {
        const char* err = cactus_last_error();
        std::string err_json = std::string("{\"error\":\"") + (err ? err : "unknown") + "\"}";
        return env->NewStringUTF(err_json.c_str());
    }
    return env->NewStringUTF(buf.data());
}

JNIEXPORT jfloatArray JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeEmbedText(
    JNIEnv* env, jclass clazz, jstring input) {
    const char* txt = env->GetStringUTFChars(input, nullptr);
    std::vector<float> vec(4096, 0.0f);
    int count = cactus_embed(txt, nullptr, 0, vec.data(), static_cast<int>(vec.size()));
    env->ReleaseStringUTFChars(input, txt);

    if (count <= 0) {
        return env->NewFloatArray(0);
    }
    jfloatArray out = env->NewFloatArray(count);
    env->SetFloatArrayRegion(out, 0, count, vec.data());
    return out;
}

JNIEXPORT jstring JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeTranscribeWhistle(
    JNIEnv* env, jclass clazz, jfloatArray pcm_samples, jstring language,
    jstring keywords, jboolean word_timestamps) {
    jsize len = env->GetArrayLength(pcm_samples);
    jfloat* pcm = env->GetFloatArrayElements(pcm_samples, nullptr);
    const char* lang = language ? env->GetStringUTFChars(language, nullptr) : nullptr;
    const char* kw = keywords ? env->GetStringUTFChars(keywords, nullptr) : nullptr;

    std::vector<char> buf(131072, 0);
    int rc = cactus_transcribe(
        pcm, len, lang, kw, word_timestamps ? 1 : 0, buf.data(), static_cast<int>(buf.size()));

    env->ReleaseFloatArrayElements(pcm_samples, pcm, JNI_ABORT);
    if (lang) env->ReleaseStringUTFChars(language, lang);
    if (kw) env->ReleaseStringUTFChars(keywords, kw);

    if (rc < 0) {
        const char* err = cactus_last_error();
        std::string err_json = std::string("{\"error\":\"") + (err ? err : "unknown") + "\"}";
        return env->NewStringUTF(err_json.c_str());
    }
    return env->NewStringUTF(buf.data());
}

JNIEXPORT jstring JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeDescribeMirage(
    JNIEnv* env, jclass clazz, jbyteArray rgb_bytes, jint width, jint height,
    jstring options_json, jstring language, jstring keywords) {
    jbyte* rgb = env->GetByteArrayElements(rgb_bytes, nullptr);
    const char* opts = options_json ? env->GetStringUTFChars(options_json, nullptr) : "{}";
    const char* lang = language ? env->GetStringUTFChars(language, nullptr) : "en";
    const char* kw = keywords ? env->GetStringUTFChars(keywords, nullptr) : nullptr;

    std::vector<char> buf(262144, 0);
    int rc = cactus_describe(
        reinterpret_cast<const unsigned char*>(rgb), width, height,
        opts, lang, kw, buf.data(), static_cast<int>(buf.size()));

    env->ReleaseByteArrayElements(rgb_bytes, rgb, JNI_ABORT);
    if (options_json) env->ReleaseStringUTFChars(options_json, opts);
    if (language) env->ReleaseStringUTFChars(language, lang);
    if (keywords) env->ReleaseStringUTFChars(keywords, kw);

    if (rc < 0) {
        const char* err = cactus_last_error();
        std::string err_json = std::string("{\"error\":\"") + (err ? err : "unknown") + "\"}";
        return env->NewStringUTF(err_json.c_str());
    }
    return env->NewStringUTF(buf.data());
}

JNIEXPORT void JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeSetThreads(
    JNIEnv* env, jclass clazz, jint threads) {
    cactus_set_threads(threads);
}

JNIEXPORT void JNICALL
Java_com_locallm_app_CactusEngineChannel_nativeReset(
    JNIEnv* env, jclass clazz) {
    cactus_reset();
    LOGI("Cactus native runtime reset (memory released)");
}

}
