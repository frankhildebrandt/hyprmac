// This target never links a recognition library or reads a recording.
#include "c-api.h"
#include <assert.h>
#include <string.h>

static int marker;
static int samples;
static int calls;
static const float audio[16000 * 42];
static const SherpaOnnxWave wave = {audio, 16000, sizeof(audio) / sizeof(*audio)};
static const SherpaOnnxOfflineRecognizerResult words = {.text = " Wörter "};

const SherpaOnnxWave *SherpaOnnxReadWave(const char *file) {
  return !strcmp(file, "audio.wav") ? &wave : NULL;
}

const SherpaOnnxOfflineRecognizer *SherpaOnnxCreateOfflineRecognizer(
    const SherpaOnnxOfflineRecognizerConfig *config) {
  const SherpaOnnxOfflineModelConfig *model = &config->model_config;
  assert(!strcmp(model->tokens, "tokens.txt"));
  assert(!strcmp(model->provider, "cpu"));
  if (model->whisper.encoder) {
    assert(!strcmp(model->whisper.encoder, "encoder"));
    assert(!strcmp(model->whisper.decoder, "decoder"));
    assert(!strcmp(model->whisper.language, "de"));
    assert(!strcmp(model->whisper.task, "transcribe"));
  } else {
    assert(!strcmp(model->transducer.encoder, "encoder"));
    assert(!strcmp(model->transducer.decoder, "decoder"));
    assert(!strcmp(model->transducer.joiner, "joiner"));
  }
  return (const SherpaOnnxOfflineRecognizer *)&marker;
}

const SherpaOnnxOfflineStream *SherpaOnnxCreateOfflineStream(
    const SherpaOnnxOfflineRecognizer *r) {
  return (const SherpaOnnxOfflineStream *)r;
}

void SherpaOnnxAcceptWaveformOffline(const SherpaOnnxOfflineStream *s,
                                     int32_t rate, const float *data, int32_t n) {
  assert(s && rate == 16000 && data == audio + samples && n > 0 && n <= 16000 * 28);
  samples += n;
}

void SherpaOnnxDecodeOfflineStream(const SherpaOnnxOfflineRecognizer *r,
                                   const SherpaOnnxOfflineStream *s) {
  assert(r && s);
  calls++;
}

const SherpaOnnxOfflineRecognizerResult *SherpaOnnxGetOfflineStreamResult(
    const SherpaOnnxOfflineStream *s) {
  assert(s);
  return &words;
}

void SherpaOnnxDestroyOfflineRecognizerResult(const SherpaOnnxOfflineRecognizerResult *r) {
  assert(r == &words);
}

void SherpaOnnxDestroyOfflineStream(const SherpaOnnxOfflineStream *s) { assert(s); }
void SherpaOnnxDestroyOfflineRecognizer(const SherpaOnnxOfflineRecognizer *r) { assert(r); }
void SherpaOnnxFreeWave(const SherpaOnnxWave *w) {
  assert(w == &wave && calls == 2 && samples == wave.num_samples);
}
