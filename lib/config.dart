const hfToken = String.fromEnvironment('HUGGINGFACE_TOKEN');

// Gated model: fine for development. A public release should switch to an
// ungated model so no token is needed.
const modelUrl =
    'https://huggingface.co/litert-community/Gemma3-1B-IT/resolve/'
    'd448835d84411a08f577e25f3afebe528402d73b/'
    'Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm';