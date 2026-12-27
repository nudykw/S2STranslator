#ifndef CPIPER_H
#define CPIPER_H

#include <stdbool.h>
#include <stdint.h>

// ---- espeak-ng phonemization (port of piper_tts espeakbridge.c) ----

bool cpiper_espeak_initialize(const char *data_dir);
bool cpiper_espeak_set_voice(const char *voice);

typedef struct {
    char *phonemes;        // malloc'ed UTF-8 IPA phoneme string
    char terminator;       // '.', '?', '!', ',', ':', ';' or 0
    int end_of_sentence;   // 1 or 0
} CEspeakClause;

// Returns 0 on success. Caller frees with cpiper_espeak_free_clauses.
int cpiper_espeak_phonemize(const char *text, CEspeakClause **out_clauses, int *out_count);

// Atomic set-voice + phonemize (espeak-ng state is process-global).
int cpiper_espeak_phonemize_voice(const char *voice, const char *text,
                                  CEspeakClause **out_clauses, int *out_count);
void cpiper_espeak_free_clauses(CEspeakClause *clauses, int count);

// ---- ONNX Runtime VITS (Piper voice) ----

typedef struct CPiperSession CPiperSession;

CPiperSession *cpiper_open(const char *model_path, int num_threads, char **error);
void cpiper_close(CPiperSession *session);

// Run the voice: ids (int64), noise_scale/length_scale/noise_w, speaker_id
// (-1 = model without sid). Returns 0 on success, out_samples malloc'ed.
int cpiper_synthesize(CPiperSession *session, const int64_t *ids, int64_t ids_len,
                      float noise_scale, float length_scale, float noise_w,
                      int64_t speaker_id, float **out_samples, int *out_count,
                      char **error);

void cpiper_free_samples(float *samples);
void cpiper_free_error(char *error);

#endif
