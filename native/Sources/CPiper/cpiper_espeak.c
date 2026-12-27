#include "cpiper.h"

#include <espeak-ng/speak_lib.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

// espeak-ng keeps global state (current voice, phoneme tables) and is not
// thread-safe: serialize all calls.
static pthread_mutex_t espeak_lock = PTHREAD_MUTEX_INITIALIZER;

#define CLAUSE_INTONATION_FULL_STOP 0x00000000
#define CLAUSE_INTONATION_COMMA 0x00001000
#define CLAUSE_INTONATION_QUESTION 0x00002000
#define CLAUSE_INTONATION_EXCLAMATION 0x00003000

#define CLAUSE_TYPE_CLAUSE 0x00040000
#define CLAUSE_TYPE_SENTENCE 0x00080000

#define CLAUSE_PERIOD (40 | CLAUSE_INTONATION_FULL_STOP | CLAUSE_TYPE_SENTENCE)
#define CLAUSE_COMMA (20 | CLAUSE_INTONATION_COMMA | CLAUSE_TYPE_CLAUSE)
#define CLAUSE_QUESTION (40 | CLAUSE_INTONATION_QUESTION | CLAUSE_TYPE_SENTENCE)
#define CLAUSE_EXCLAMATION (45 | CLAUSE_INTONATION_EXCLAMATION | CLAUSE_TYPE_SENTENCE)
#define CLAUSE_COLON (30 | CLAUSE_INTONATION_FULL_STOP | CLAUSE_TYPE_CLAUSE)
#define CLAUSE_SEMICOLON (30 | CLAUSE_INTONATION_COMMA | CLAUSE_TYPE_CLAUSE)

static char *initialized_data_dir = NULL;

bool cpiper_espeak_initialize(const char *data_dir) {
    pthread_mutex_lock(&espeak_lock);
    if (initialized_data_dir != NULL) {
        if (strcmp(initialized_data_dir, data_dir) == 0) {
            pthread_mutex_unlock(&espeak_lock);
            return true;
        }
        espeak_Terminate();
        free(initialized_data_dir);
        initialized_data_dir = NULL;
    }
    int sample_rate = espeak_Initialize(AUDIO_OUTPUT_SYNCHRONOUS, 0, data_dir, 0);
    if (sample_rate < 0) {
        pthread_mutex_unlock(&espeak_lock);
        return false;
    }
    initialized_data_dir = strdup(data_dir);
    pthread_mutex_unlock(&espeak_lock);
    return true;
}

bool cpiper_espeak_set_voice(const char *voice) {
    pthread_mutex_lock(&espeak_lock);
    bool ok = espeak_SetVoiceByName(voice) == EE_OK;
    pthread_mutex_unlock(&espeak_lock);
    return ok;
}

static char terminator_char(int terminator) {
    switch (terminator & 0x000FFFFF) {
        case CLAUSE_PERIOD: return '.';
        case CLAUSE_QUESTION: return '?';
        case CLAUSE_EXCLAMATION: return '!';
        case CLAUSE_COMMA: return ',';
        case CLAUSE_COLON: return ':';
        case CLAUSE_SEMICOLON: return ';';
        default: return 0;
    }
}

int cpiper_espeak_phonemize(const char *text, CEspeakClause **out_clauses, int *out_count) {
    if (out_clauses == NULL || out_count == NULL) {
        return -1;
    }
    *out_clauses = NULL;
    *out_count = 0;
    if (text == NULL) {
        return 0;
    }
    pthread_mutex_lock(&espeak_lock);

    int capacity = 8;
    int count = 0;
    CEspeakClause *clauses = (CEspeakClause *)calloc((size_t)capacity, sizeof(CEspeakClause));
    if (clauses == NULL) {
        return -1;
    }

    const char *remaining = text;
    while (remaining != NULL && *remaining != 0) {
        const char *clause_start = remaining;
        const char *phonemes = espeak_TextToPhonemes(
            (const void **)&remaining, espeakCHARS_AUTO, espeakPHONEMES_IPA);
        if (phonemes == NULL) {
            break;
        }
        // espeak-ng 1.52 has no espeak_TextToPhonemesWithTerminator: recover
        // the clause terminator from the consumed text slice instead.
        int terminator = 0;
        const char *consumed_end = remaining != NULL ? remaining : clause_start + strlen(clause_start);
        for (const char *p = clause_start; p < consumed_end; p++) {
            switch (*p) {
                case '.': terminator = CLAUSE_PERIOD; break;
                case '?': terminator = CLAUSE_QUESTION; break;
                case '!': terminator = CLAUSE_EXCLAMATION; break;
                case ',': terminator = CLAUSE_COMMA; break;
                case ':': terminator = CLAUSE_COLON; break;
                case ';': terminator = CLAUSE_SEMICOLON; break;
                default: break;
            }
        }
        if (count == capacity) {
            capacity *= 2;
            CEspeakClause *grown = (CEspeakClause *)realloc(clauses, (size_t)capacity * sizeof(CEspeakClause));
            if (grown == NULL) {
                cpiper_espeak_free_clauses(clauses, count);
                pthread_mutex_unlock(&espeak_lock);
                return -1;
            }
            clauses = grown;
        }
        clauses[count].phonemes = strdup(phonemes);
        clauses[count].terminator = terminator_char(terminator);
        clauses[count].end_of_sentence = ((terminator & CLAUSE_TYPE_SENTENCE) == CLAUSE_TYPE_SENTENCE) ? 1 : 0;
        count++;
    }

    *out_clauses = clauses;
    *out_count = count;
    pthread_mutex_unlock(&espeak_lock);
    return 0;
}

void cpiper_espeak_free_clauses(CEspeakClause *clauses, int count) {
    if (clauses == NULL) {
        return;
    }
    for (int i = 0; i < count; i++) {
        free(clauses[i].phonemes);
    }
    free(clauses);
}

int cpiper_espeak_phonemize_voice(const char *voice, const char *text,
                                  CEspeakClause **out_clauses, int *out_count) {
    if (out_clauses == NULL || out_count == NULL || voice == NULL) {
        return -1;
    }
    pthread_mutex_lock(&espeak_lock);
    if (espeak_SetVoiceByName(voice) != EE_OK) {
        pthread_mutex_unlock(&espeak_lock);
        return -1;
    }
    // Inline the phonemize loop (we already hold the lock).
    *out_clauses = NULL;
    *out_count = 0;
    if (text == NULL || *text == 0) {
        pthread_mutex_unlock(&espeak_lock);
        return 0;
    }
    int capacity = 8;
    int count = 0;
    CEspeakClause *clauses = (CEspeakClause *)calloc((size_t)capacity, sizeof(CEspeakClause));
    if (clauses == NULL) {
        pthread_mutex_unlock(&espeak_lock);
        return -1;
    }
    const char *remaining = text;
    while (remaining != NULL && *remaining != 0) {
        const char *clause_start = remaining;
        const char *phonemes = espeak_TextToPhonemes(
            (const void **)&remaining, espeakCHARS_AUTO, espeakPHONEMES_IPA);
        if (phonemes == NULL) {
            break;
        }
        int terminator = 0;
        const char *consumed_end = remaining != NULL ? remaining : clause_start + strlen(clause_start);
        for (const char *p = clause_start; p < consumed_end; p++) {
            switch (*p) {
                case '.': terminator = CLAUSE_PERIOD; break;
                case '?': terminator = CLAUSE_QUESTION; break;
                case '!': terminator = CLAUSE_EXCLAMATION; break;
                case ',': terminator = CLAUSE_COMMA; break;
                case ':': terminator = CLAUSE_COLON; break;
                case ';': terminator = CLAUSE_SEMICOLON; break;
                default: break;
            }
        }
        if (count == capacity) {
            capacity *= 2;
            CEspeakClause *grown = (CEspeakClause *)realloc(clauses, (size_t)capacity * sizeof(CEspeakClause));
            if (grown == NULL) {
                cpiper_espeak_free_clauses(clauses, count);
                pthread_mutex_unlock(&espeak_lock);
                return -1;
            }
            clauses = grown;
        }
        clauses[count].phonemes = strdup(phonemes);
        clauses[count].terminator = terminator_char(terminator);
        clauses[count].end_of_sentence = ((terminator & CLAUSE_TYPE_SENTENCE) == CLAUSE_TYPE_SENTENCE) ? 1 : 0;
        count++;
    }
    *out_clauses = clauses;
    *out_count = count;
    pthread_mutex_unlock(&espeak_lock);
    return 0;
}
