/*
 * @Description:
 * @version:
 * @Author: rfge
 * @Date: 2020-10-28 23:32:41
 * @LastEditors: rfge
 * @LastEditTime: 2020-12-29 10:10:30
 */

#include <fstream>
#include <assert.h>
#include <cstring>
#include <atomic>

#include "sample_common.h"


FILE *fin = nullptr;
std::atomic_bool ttsFinished(false);
int wakeupFlage = 0;
void OnOutput(AIKIT_HANDLE *handle, const AIKIT_OutputData *output)
{
    printf("OnOutput abilityID :%s\n", handle->abilityID);
    printf("OnOutput key:%s\n", output->node->key);
    if (!strcmp(handle->abilityID, IVW_ABILITY) || !strcmp(handle->abilityID, CNENIVW_ABILITY))
    {
        printf("OnOutput value:%s\n", (char*)output->node->value);
        wakeupFlage = 1;
    }
        
    if ((output->node->value) && (fin != nullptr))
    {
        fwrite(output->node->value, sizeof(char), output->node->len, fin);
    }
}

void OnEvent(AIKIT_HANDLE *handle, AIKIT_EVENT eventType, const AIKIT_OutputEvent *eventValue)
{
    printf("OnEvent:%d\n", eventType);
    if (eventType == AIKIT_Event_End)
    {
        ttsFinished = true;
    }
}

void OnError(AIKIT_HANDLE *handle, int32_t err, const char *desc)
{
    printf("OnError:%d\n", err);
}

int main()
{
    system("chcp 65001");
    int loop_count = 1;

    /**
     * 配置授权离线能力，如果需配置多个能力，可以用";"分隔开, 如"e867a88f2;ece9d3c90"
     * 语音唤醒 id = e867a88f2
     * 离线命令词识别 id = e75f07b62
     * 离线语音合成 id = e2e44feff
    */
    const char *ability_id = "";  //ability_id为必填
    //const char* ability_id = "e867a88f2;e75f07b62;e2e44feff";
    if (strlen(ability_id) == 0)
    {
        printf("ability_id is empty!!\n");
        return -1;
    }
    AIKIT_Configurator::builder()
        .app()
            .appID("")
            .apiSecret("")
            .apiKey("")
            .workDir("./")
            .resDir("./resource")
        .auth()
            .authType(0)
            .ability(ability_id)        //必填，ability_id的数量和能力使用的数量一致
        .log()
            .logLevel(LOG_LVL_INFO)
            .logMode(2)
            .logPath("./aikit.log");
    int ret = AIKIT_Init();
    if (ret != 0)
    {
        printf("AIKIT_Init failed:%d\n", ret);
        return -1;
    }
    AIKIT_Callbacks cbs = {OnOutput, OnEvent, OnError};

    ret = Ivw70Init();      
    if (ret != 0)
        goto exit;
    while (loop_count--)
    {
        TestIvw70(cbs);
        TestESR(cbs);
        TestXtts(cbs);
    }

 
exit:
    Ivw70Uninit();      //需要和Ivw70Init成对出现
    AIKIT_UnInit();
    return 0;
}
