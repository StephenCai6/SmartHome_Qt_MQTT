
#include "sample_common.h"


void TestCnenIvw70(const AIKIT_Callbacks& cbs)
{
	AIKIT_ParamBuilder* paramBuilder = nullptr;
	
	int ret = 0;
	int times = 1;
	int aud_src = 0;
	int loop = 3;

	printf("======================= CnenIVW Start ===========================\n");

	AIKIT_RegisterAbilityCallback(CNENIVW_ABILITY, cbs);

	ret = AIKIT_EngineInit(CNENIVW_ABILITY, nullptr);
	if (ret != 0) {
		printf("AIKIT_EngineInit failed:%d\n", ret);
		goto exit;
	}

	paramBuilder = AIKIT_ParamBuilder::create();

	if (times == 1) {
		AIKIT_CustomData customData;
		customData.key = "key_word";
		customData.index = 0;
		customData.from = AIKIT_DATA_PTR_PATH;
		customData.value = (void*)".\\resource\\cnenivw\\keyword-nhxd.txt";
		customData.len = strlen(".\\resource\\cnenivw\\keyword-nhxd.txt");
		customData.next = nullptr;
		customData.reserved = nullptr;
		printf("AIKIT_LoadData start!\n");
		ret = AIKIT_LoadData(CNENIVW_ABILITY, &customData);
		printf("AIKIT_LoadData end!\n");
		printf("AIKIT_LoadData:%d\n", ret);
		if (ret != 0) {
			goto  exit;
		}
		times++;
	}


	paramBuilder->param("wdec_param_nCmThreshold", "0 0:999", strlen("0 0:999"));
	paramBuilder->param("langType", 0);		//0-ÖÐÎÄ 1-Ó¢ÎÄ

	system("chcp 65001");
	printf("===========================\n");
	printf("where is audio data from? \n0: audio file\n1: microphone\n");
	printf("===========================\n");

	scanf("%d", &aud_src);
	if (aud_src)
	{
		ivw_microphone(paramBuilder,CNENIVW_ABILITY,1);
	}
	else
	{
		while (loop--)
			ivw_file(paramBuilder, CNENIVW_ABILITY, ".\\resource\\cnenivw\\testAudio\\test.wav");
	}

exit:

	if (paramBuilder != nullptr) {
		delete paramBuilder;
		paramBuilder = nullptr;
	}

	AIKIT_UnLoadData(CNENIVW_ABILITY, "key_word", 0);
	AIKIT_EngineUnInit(CNENIVW_ABILITY);

	printf("======================= CnenIVW End ===========================\n");
}
