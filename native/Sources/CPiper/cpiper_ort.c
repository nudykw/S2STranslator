#include "cpiper.h"

#include <onnxruntime_c_api.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct CPiperSession {
    const OrtApi *api;
    OrtEnv *env;
    OrtSession *session;
    OrtMemoryInfo *memory_info;
};

static char *copy_string(const char *s) {
    if (s == NULL) {
        return NULL;
    }
    return strdup(s);
}

static void set_error(char **error, const char *message) {
    if (error != NULL) {
        *error = copy_string(message);
    }
}

static void set_ort_error(char **error, const OrtApi *api, OrtStatus *status) {
    if (status == NULL) {
        return;
    }
    const char *message = api->GetErrorMessage(status);
    set_error(error, message != NULL ? message : "onnxruntime error");
    api->ReleaseStatus(status);
}

CPiperSession *cpiper_open(const char *model_path, int num_threads, char **error) {
    if (error != NULL) {
        *error = NULL;
    }
    const OrtApi *api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
    if (api == NULL) {
        set_error(error, "onnxruntime: unsupported API version");
        return NULL;
    }

    CPiperSession *session = (CPiperSession *)calloc(1, sizeof(CPiperSession));
    if (session == NULL) {
        set_error(error, "out of memory");
        return NULL;
    }
    session->api = api;

    OrtStatus *status = api->CreateEnv(ORT_LOGGING_LEVEL_WARNING, "s2st-piper", &session->env);
    if (status != NULL) {
        set_ort_error(error, api, status);
        free(session);
        return NULL;
    }

    OrtSessionOptions *options = NULL;
    status = api->CreateSessionOptions(&options);
    if (status != NULL) {
        set_ort_error(error, api, status);
        cpiper_close(session);
        return NULL;
    }
    int threads = num_threads > 0 ? num_threads : 2;
    api->SetIntraOpNumThreads(options, threads);
    api->SetInterOpNumThreads(options, 1);
    api->SetSessionGraphOptimizationLevel(options, ORT_ENABLE_ALL);

    status = api->CreateSession(session->env, model_path, options, &session->session);
    api->ReleaseSessionOptions(options);
    if (status != NULL) {
        set_ort_error(error, api, status);
        cpiper_close(session);
        return NULL;
    }

    status = api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &session->memory_info);
    if (status != NULL) {
        set_ort_error(error, api, status);
        cpiper_close(session);
        return NULL;
    }

    return session;
}

void cpiper_close(CPiperSession *session) {
    if (session == NULL) {
        return;
    }
    const OrtApi *api = session->api;
    if (session->memory_info != NULL) {
        api->ReleaseMemoryInfo(session->memory_info);
    }
    if (session->session != NULL) {
        api->ReleaseSession(session->session);
    }
    if (session->env != NULL) {
        api->ReleaseEnv(session->env);
    }
    free(session);
}

int cpiper_synthesize(CPiperSession *session, const int64_t *ids, int64_t ids_len,
                      float noise_scale, float length_scale, float noise_w,
                      int64_t speaker_id, float **out_samples, int *out_count,
                      char **error) {
    if (error != NULL) {
        *error = NULL;
    }
    if (session == NULL || ids == NULL || ids_len <= 0 || out_samples == NULL || out_count == NULL) {
        set_error(error, "invalid arguments");
        return -1;
    }
    const OrtApi *api = session->api;
    OrtStatus *status = NULL;

    int64_t input_dims[2] = {1, ids_len};
    OrtValue *input_tensor = NULL;
    status = api->CreateTensorWithDataAsOrtValue(
        session->memory_info, (void *)ids, (size_t)ids_len * sizeof(int64_t),
        input_dims, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &input_tensor);
    if (status != NULL) {
        set_ort_error(error, api, status);
        return -1;
    }

    int64_t lengths_data[1] = {ids_len};
    int64_t lengths_dims[1] = {1};
    OrtValue *lengths_tensor = NULL;
    status = api->CreateTensorWithDataAsOrtValue(
        session->memory_info, lengths_data, sizeof(int64_t),
        lengths_dims, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &lengths_tensor);
    if (status != NULL) {
        set_ort_error(error, api, status);
        api->ReleaseValue(input_tensor);
        return -1;
    }

    float scales_data[3] = {noise_scale, length_scale, noise_w};
    int64_t scales_dims[1] = {3};
    OrtValue *scales_tensor = NULL;
    status = api->CreateTensorWithDataAsOrtValue(
        session->memory_info, scales_data, sizeof(scales_data),
        scales_dims, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &scales_tensor);
    if (status != NULL) {
        set_ort_error(error, api, status);
        api->ReleaseValue(input_tensor);
        api->ReleaseValue(lengths_tensor);
        return -1;
    }

    int64_t sid_data[1] = {speaker_id};
    int64_t sid_dims[1] = {1};
    OrtValue *sid_tensor = NULL;
    int use_sid = speaker_id >= 0;
    if (use_sid) {
        status = api->CreateTensorWithDataAsOrtValue(
            session->memory_info, sid_data, sizeof(int64_t),
            sid_dims, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &sid_tensor);
        if (status != NULL) {
            set_ort_error(error, api, status);
            api->ReleaseValue(input_tensor);
            api->ReleaseValue(lengths_tensor);
            api->ReleaseValue(scales_tensor);
            return -1;
        }
    }

    const char *input_names[4] = {"input", "input_lengths", "scales", "sid"};
    const OrtValue *input_values[4] = {input_tensor, lengths_tensor, scales_tensor, sid_tensor};
    int input_count = use_sid ? 4 : 3;
    const char *output_names[1] = {"output"};
    OrtValue *output_tensor = NULL;

    status = api->Run(session->session, NULL, input_names, input_values, (size_t)input_count,
                      output_names, 1, &output_tensor);
    api->ReleaseValue(input_tensor);
    api->ReleaseValue(lengths_tensor);
    api->ReleaseValue(scales_tensor);
    if (use_sid && sid_tensor != NULL) {
        api->ReleaseValue(sid_tensor);
    }
    if (status != NULL) {
        set_ort_error(error, api, status);
        return -1;
    }

    float *data = NULL;
    status = api->GetTensorMutableData(output_tensor, (void **)&data);
    if (status != NULL) {
        set_ort_error(error, api, status);
        api->ReleaseValue(output_tensor);
        return -1;
    }
    size_t element_count = 0;
    status = api->GetTensorShapeElementCount(output_tensor, &element_count);
    if (status != NULL) {
        set_ort_error(error, api, status);
        api->ReleaseValue(output_tensor);
        return -1;
    }
    if (element_count == 0 || data == NULL) {
        // Fallback: compute from tensor shape.
        OrtTensorTypeAndShapeInfo *info = NULL;
        if (api->GetTensorTypeAndShape(output_tensor, &info) == NULL && info != NULL) {
            size_t dims_count = 0;
            if (api->GetDimensionsCount(info, &dims_count) == NULL && dims_count > 0) {
                int64_t dims[8];
                if (dims_count > 8) dims_count = 8;
                if (api->GetDimensions(info, dims, dims_count) == NULL) {
                    size_t product = 1;
                    for (size_t i = 0; i < dims_count; i++) {
                        if (dims[i] > 0) product *= (size_t)dims[i];
                    }
                    element_count = product;
                }
            }
            api->ReleaseTensorTypeAndShapeInfo(info);
        }
    }
    if (element_count == 0 || data == NULL) {
        char msg[128];
        snprintf(msg, sizeof(msg), "empty output tensor (count=%zu)", element_count);
        set_error(error, msg);
        api->ReleaseValue(output_tensor);
        return -1;
    }
    float *result = (float *)malloc(element_count * sizeof(float));
    if (result == NULL) {
        set_error(error, "out of memory");
        api->ReleaseValue(output_tensor);
        return -1;
    }
    memcpy(result, data, element_count * sizeof(float));
    api->ReleaseValue(output_tensor);

    *out_samples = result;
    *out_count = (int)element_count;
    return 0;
}

void cpiper_free_samples(float *samples) {
    free(samples);
}

void cpiper_free_error(char *error) {
    free(error);
}
