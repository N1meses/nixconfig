{
  ornith-35b = {
    repo = "ornith-ai/Ornith-1.5-35B-A3B-GGUF";
    rev = "12393612fd4f730ff5aadc23e9b8f9648aa49ceb";
    file = "Ornith-1.5-35B-Q4_K_M.gguf";
    sha256 = "42739874cc2ccfdb8523b23fbe52e29b2a7555c8176737ca9ca0b5d59859d41f";
    ctx = 131072;
  };

  gemma-12b = {
    repo = "google/gemma-4-12B-it-qat-q4_0-gguf";
    rev = "29d097773436b69ff9feafd636ab4cf873786537";
    file = "gemma-4-12b-it-qat-q4_0.gguf";
    sha256 = "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b";
    ctx = 262144;
  };

  bonsai-27b = {
    repo = "prism-ml/Ternary-Bonsai-2.5-27B-GGUF";
    rev = "28a7093cc25bc151cc2b284c5570f12ce343fdcf";
    file = "Ternary-Bonsai-2.5-27B-Q2_0-mtp.gguf";
    sha256 = "b0f83de8481c3200c529aef5fb495dbfedf2a4a3f017f7a3ea0a69c67be1d306";
    ctx = 262144;
    cacheType = "q4_0";
    extraArgs = [
      "--spec-type draft-mtp --spec-draft-n-min 0 --spec-draft-n-max 3 --spec-draft-p-min 0"
      "--fit off -ngl all"
      "-np 1"
    ];
  };

  # Needs llama.cpp >= 1.1.0. MoE (26B, 8 of 128 experts active); exceeds 16 GB VRAM, experts spill to CPU.
  inkling-mini = {
    repo = "unsloth/Inkling-2-Mini-GGUF";
    rev = "8078d149286eec7193795413b9e0643da6d11fa1";
    file = "Inkling-2-Mini-UD-Q4_K_M.gguf";
    sha256 = "78fcedcf93c5d1bfe83e225513b71392bb52259be0eaa5f8899c856a2e5834ae";
    ctx = 131072;
    draft = {
      file = "dspark-Inkling-2-Mini-Q8_0.gguf";
      sha256 = "3da00cf7c31bbe5662b3c0d373ecf782d74d32ef43990acc158ce60c2add72e0";
    };
    extraArgs = [ "--spec-type draft-dspark --spec-draft-n-max 3" ];
  };

  # Needs llama.cpp >= 1.1.1. 36 GB: most of it lives in system RAM.
  qwen4-35b = {
    repo = "ggml-org/Qwen4-35B-A3B-GGUF";
    rev = "139730111990ae9f6dee8c4660d15a3b7a127c95";
    file = "Qwen4-35B-A3B-Q4_K_M.gguf";
    sha256 = "064e8f1ca0dd253ca8e6ee0120824aec43c005163654e69f7f770bf640197dea";
    ctx = 131072;
  };

  qwen-pi-27b = {
    repo = "netprojects/Qwen3.8-27B-pi-adapted-GGUF";
    rev = "5ee3670ab733347c4e562b87ee98fecb576e285a";
    file = "Qwen3.8-27B-pi-IQ3_XXS.gguf";
    sha256 = "e48e3f682e15bf8a6ff0db72bab313cbb12f99a81b1bbca7312b77338ea15725";
    ctx = 81920;
    cacheType = "q4_0";
    extraArgs = [
      "--reasoning off"
      "--spec-type draft-mtp"
      "--fit off -ngl all"
    ];
  };
}
