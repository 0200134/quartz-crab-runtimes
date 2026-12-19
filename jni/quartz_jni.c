#include <jni.h>
#include <stdint.h>

extern int quartz_execute(const unsigned char code[256], int length, int *result);

JNIEXPORT jlong JNICALL
Java_com_snoak_py_QuartzEngine_executeNative(JNIEnv *env, jclass type,
                                              jbyteArray code) {
    unsigned char bytes[256] = {0};
    int result = 0;
    int status;
    jsize length;
    (void)type;

    if (code == NULL) {
        return (jlong)100 << 32;
    }
    length = (*env)->GetArrayLength(env, code);
    if (length > 256) {
        return (jlong)100 << 32;
    }
    (*env)->GetByteArrayRegion(env, code, 0, length, (jbyte *)bytes);
    if ((*env)->ExceptionCheck(env)) {
        return 0;
    }
    status = quartz_execute(bytes, (int)length, &result);
    return ((jlong)status << 32) | (jlong)(uint32_t)result;
}
