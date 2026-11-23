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
    repo = "prism-ml/Ternary-Bonsai-2-27B-gguf";
    rev = "839bd57023c1558945afea70a74fa83c054f35f9";
    file = "Ternary-Bonsai-2-27B-Q2_0.gguf";
    sha256 = "4f99aed01b8a877e153f9aa6569a4440fe17c59701cc0953e36d7f460549e70e";
    ctx = 262144;
    cacheType = "q4_0";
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
