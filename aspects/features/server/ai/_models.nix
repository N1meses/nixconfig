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

  qwen-27b = {
    repo = "unsloth/Qwen3.8-27B-GGUF";
    rev = "4af51b3542f775b0a8e4b310bfb3f17e01c306c9";
    file = "Qwen3.8-27B-UD-Q3_K_XL.gguf";
    sha256 = "7b20f0679da6f5c6ec7971e241630f44fe1e123e5c99bfea90c433268b355723";
    ctx = 81920;
    cacheType = "q4_0";
    extraArgs = [ "--fit-target 256" ];
  };
}
