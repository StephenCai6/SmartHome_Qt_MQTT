
#include "sample_common.h"

static int ivw_microphone(AIKIT_ParamBuilder* paramBuilder, const char* ability_id, int specifyData_count)
{
	int ret = 0;
	AIKIT_DataBuilder* dataBuilder = nullptr;
	AIKIT_HANDLE* handle = nullptr;
	AiAudio* aiAudio_raw = nullptr;
	DWORD bufsize;

	HWAVEIN hWaveIn = nullptr;  //输入设备
	WAVEFORMATEX waveform; //采集音频的格式，结构体
	BYTE* pBuffer;//采集音频时的数据缓存
	WAVEHDR wHdr; //采集音频时包含数据缓存的结构体
	HANDLE          wait;

	waveform.wFormatTag = WAVE_FORMAT_PCM;//声音格式为PCM
	waveform.nSamplesPerSec = 16000;//音频采样率
	waveform.wBitsPerSample = 16;//采样比特
	waveform.nChannels = 1;//采样声道数
	waveform.nAvgBytesPerSec = 16000;//每秒的数据率
	waveform.nBlockAlign = 2;//一个块的大小，采样bit的字节数乘以声道数
	waveform.cbSize = 0;//一般为0

	wait = CreateEvent(NULL, 0, 0, NULL);
	//使用waveInOpen函数开启音频采集
	waveInOpen(&hWaveIn, WAVE_MAPPER, &waveform, (DWORD_PTR)wait, 0L, CALLBACK_EVENT);


	int* index = (int*)malloc(specifyData_count * sizeof(int));
	for (int i = 0; i < specifyData_count; ++i)
	{
		index[i] = i;
	}
	ret = AIKIT_SpecifyDataSet(ability_id, "key_word", index, specifyData_count);
	free(index);
	printf("AIKIT_SpecifyDataSet:%d\n", ret);
	if (ret != 0) {
		return ret;
	}

	ret = AIKIT_Start(ability_id, AIKIT_Builder::build(paramBuilder), nullptr, &handle);
	printf("AIKIT_Start:%d\n", ret);
	if (ret != 0) {
		return ret;
	}

	bufsize = 1024 * 500;//开辟适当大小的内存存储音频数据，可适当调整内存大小以增加录音时间，或采取其他的内存管理方案
	pBuffer = (BYTE*)malloc(bufsize);
	wHdr.lpData = (LPSTR)pBuffer;
	wHdr.dwBufferLength = bufsize;
	wHdr.dwBytesRecorded = 0;
	wHdr.dwUser = 0;
	wHdr.dwFlags = 0;
	wHdr.dwLoops = 1;
	waveInPrepareHeader(hWaveIn, &wHdr, sizeof(WAVEHDR));//准备一个波形数据块头用于录音
	waveInAddBuffer(hWaveIn, &wHdr, sizeof(WAVEHDR));//指定波形数据块为录音输入缓存
	waveInStart(hWaveIn);//开始录音

	int len = 0;
	int audio_count = 0;
	int count = 0;
	dataBuilder = AIKIT_DataBuilder::create();
	AIKIT_DataStatus status = AIKIT_DataBegin;
	//while (audio_count< bufsize && wakeupFlage!=1)//单次唤醒
	while (audio_count < bufsize)//持续唤醒
	{
		Sleep(200);//等待声音录制5s
		len = 10 * FRAME_LEN; //16k音频，10帧 （时长200ms）

		if (audio_count >= wHdr.dwBytesRecorded)
		{
			len = 0;
			status = AIKIT_DataEnd;
		}

		printf(">>>>>>>>count=%d\n", count++);
		dataBuilder->clear();
		aiAudio_raw = AiAudio::get("wav")->data((const char*)&pBuffer[audio_count], len)->valid();
		dataBuilder->payload(aiAudio_raw);
		ret = AIKIT_Write(handle, AIKIT_Builder::build(dataBuilder));
		if (ret != 0) {
			printf("AIKIT_Write:%d\n", ret);
			goto  exit;
		}

		status = AIKIT_DataContinue;
		audio_count += len;

	}

exit:
	if (handle != nullptr)
		AIKIT_End(handle);
	if (hWaveIn != NULL)
	{
		waveInStop(hWaveIn);
		waveInReset(hWaveIn);//停止录音
		waveInClose(hWaveIn);
		hWaveIn = nullptr;
	}
	if (NULL != pBuffer)
	{
		free(pBuffer);
	}
	if (dataBuilder != nullptr) {
		delete dataBuilder;
		dataBuilder = nullptr;
	}

	return ret;
}

static int ivw_file(AIKIT_ParamBuilder* paramBuilder, const char* ability_id, const char* test_audio)
{
	int ret = 0;
	AIKIT_DataBuilder* dataBuilder = nullptr;
	AIKIT_HANDLE* handle = nullptr;
	AiAudio* aiAudio_raw = nullptr;
	FILE* file = nullptr;
	char data[320] = { 0 };
	long fileSize = 0;
	long readLen = 0;
	int index[] = { 0 };

	ret = AIKIT_SpecifyDataSet(ability_id, "key_word", index, 1);
	printf("AIKIT_SpecifyDataSet:%d\n", ret);
	if (ret != 0) {
		goto  exit;
	}

	ret = AIKIT_Start(ability_id, AIKIT_Builder::build(paramBuilder), nullptr, &handle);
	printf("AIKIT_Start:%d\n", ret);
	if (ret != 0) {
		goto  exit;
	}

	//file = fopen(".\\resource\\ivw70\\testAudio\\test.wav", "rb");
	file = fopen(test_audio, "rb");
	if (file == nullptr) {
		printf("fopen failed\n");
		goto exit;
	}
	fseek(file, 0, SEEK_END);
	fileSize = ftell(file);
	fseek(file, 0, SEEK_SET);

	dataBuilder = AIKIT_DataBuilder::create();

	while (fileSize > 0) {
		readLen = fread(data, 1, sizeof(data), file);
		dataBuilder->clear();

		aiAudio_raw = AiAudio::get("wav")->data(data, 320)->valid();
		dataBuilder->payload(aiAudio_raw);
		ret = AIKIT_Write(handle, AIKIT_Builder::build(dataBuilder));
		if (ret != 0) {
			printf("AIKIT_Write:%d\n", ret);
			goto  exit;
		}
		fileSize -= readLen;
	}
	ret = AIKIT_End(handle);

exit:
	if (handle != nullptr)
		AIKIT_End(handle);
	if (file != nullptr) {
		fclose(file);
		file = nullptr;
	}
	if (dataBuilder != nullptr) {
		delete dataBuilder;
		dataBuilder = nullptr;
	}

	return ret;
}

void TestIvw70(const AIKIT_Callbacks& cbs)
{
	AIKIT_ParamBuilder* paramBuilder = nullptr;
	AIKIT_OutputData* output = nullptr;
	int index[] = { 0 };
	int ret = 0;
	int times = 1;
	int aud_src = 0;
	int loop = 1;

	printf("======================= IVW70 Start ===========================\n");

	AIKIT_RegisterAbilityCallback(IVW_ABILITY, cbs);

	/*ret = AIKIT_EngineInit(IVW_ABILITY, nullptr);
	if (ret != 0) {
		printf("AIKIT_EngineInit failed:%d\n", ret);
		goto exit;
	}*/

	paramBuilder = AIKIT_ParamBuilder::create();

	/*if (times == 1) {
		AIKIT_CustomData customData;
		customData.key = "key_word";
		customData.index = 0;
		customData.from = AIKIT_DATA_PTR_PATH;
		customData.value = (void*)".\\resource\\ivw70\\xbxb.txt";
		customData.len = strlen(".\\resource\\ivw70\\xbxb.txt");
		customData.next = nullptr;
		customData.reserved = nullptr;
		printf("AIKIT_LoadData start!\n");  
		ret = AIKIT_LoadData(IVW_ABILITY, &customData);
		printf("AIKIT_LoadData end!\n");
		printf("AIKIT_LoadData:%d\n", ret);
		if (ret != 0) {
			goto  exit;
		}
		times++;
	}*/

	paramBuilder->param("wdec_param_nCmThreshold", "0 0:900", strlen("0 0:900"));
	paramBuilder->param("gramLoad", true);

	//system("chcp 65001");
	printf("===========================\n");
	printf("where is audio data from? \n0: audio file\n1: microphone\n");
	printf("===========================\n");

	scanf("%d", &aud_src);
	if (aud_src)
	{
		ivw_microphone(paramBuilder,IVW_ABILITY,1);
	}
	else
	{
		while (loop--)
			ivw_file(paramBuilder,IVW_ABILITY, ".\\resource\\ivw70\\testAudio\\xbxb.pcm");
	}

exit:

	if (paramBuilder != nullptr) {
		delete paramBuilder;
		paramBuilder = nullptr;
	}

	/*AIKIT_UnLoadData(IVW_ABILITY, "key_word", 0);*/
	/*AIKIT_EngineUnInit(IVW_ABILITY);*/

	printf("======================= IVW70 End ===========================\n");
}

int Ivw70Init()
{
	int ret = 0;
	ret = AIKIT_EngineInit(IVW_ABILITY, nullptr);       //唤醒能力的引擎初始化不能循环调用，需要放在循环外面
	if (ret != 0) {
		printf("AIKIT_EngineInit failed:%d\n", ret);
		return -1;
	}

	AIKIT_CustomData customData;
	customData.key = "key_word";
	customData.index = 0;
	customData.from = AIKIT_DATA_PTR_PATH;
	customData.value = (void*)".\\resource\\ivw70\\xbxb.txt";
	customData.len = strlen(".\\resource\\ivw70\\xbxb.txt");
	customData.next = nullptr;
	customData.reserved = nullptr;
	printf("AIKIT_LoadData start!\n");
	ret = AIKIT_LoadData(IVW_ABILITY, &customData);
	printf("AIKIT_LoadData end!\n");
	printf("AIKIT_LoadData:%d\n", ret);
	if (ret != 0) {
		return ret;
	}

	return ret;
}

int Ivw70Uninit()
{
	AIKIT_UnLoadData(IVW_ABILITY, "key_word", 0);	//0-index，需要和加载资源时的index相对应
	AIKIT_EngineUnInit(IVW_ABILITY);                //唤醒能力的引擎逆初始化，必须和唤醒能力的引擎初始化成对出现

	return 0;
}


