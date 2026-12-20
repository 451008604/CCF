import { _decorator, isValid, Label, Node } from 'cc';
import { NodePaths } from '../../../Core/NodePaths';
import { ResPaths } from '../../../Core/ResPaths';
import { ComponentBase } from '../../../Core/Scripts/Components/ComponentBase';
import { FrameEnumEventMsgID } from '../../../Core/Scripts/FrameEnum';
import { Crypt } from '../../../Core/Scripts/Utils/Crypt';
import { Time } from '../../../Core/Scripts/Utils/Time';
import { ExampleItem } from './ExampleItem';
const { ccclass } = _decorator;

/**
 * 异步资源与框架能力实验室。演示：
 * 1. UIMgr：多场景切换（MainScene / ExampleScene / ExampleSubScene）与弹窗打开
 * 2. ResMgr：GetJson、GetText、loadResDir、GetPrefabNode、releaseRes 异步加载与释放
 * 3. 模拟 5 秒远程异步加载挂载：演示正常延迟挂载、重复点击竞态丢弃、以及节点/场景中途销毁后的过期挂载拦截
 * 4. BundleMgr：getBundle 分包获取与进度回调
 * 5. StorageMgr：加密存储（数字、JSON）读取与清除
 * 6. TimerMgr：addTimer 倒计时与 removeTimer 取消（含销毁自动清理）
 * 7. Crypt：AES 字符串加解密与 MD5 摘要/签名
 * 8. AudioMgr：音乐/音效音量读取与持久化调节
 * 9. LangMgr：多语言切换与 LangChange 响应
 */
@ccclass('ExampleSubScene')
export class ExampleSubScene extends ComponentBase {
    private loadReqId = 0;
    private prefabCounter = 0;
    private timerId: number | null = null;
    private timerRemain = 0;
    private remoteCountdownTimer: ReturnType<typeof setInterval> | null = null;

    protected onLoadAfter(): void {
        // 场景切换
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_back, () => {
            app.ui.switchScene(ResPaths.ExampleBundle.ExampleScenePrefab);
        });
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_home, () => {
            app.ui.switchScene(ResPaths.MainBundle.MainScenePrefab);
        });

        // 异步资源与分包加载
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_load_json, this.onLoadJson);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_load_text, this.onLoadText);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_load_dir, this.onLoadDir);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_load_prefab, this.onLoadPrefab);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_remote_5s, this.onRemoteLoad5s);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_remote_5s_destroy, this.onRemoteLoad5sThenDestroy);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_release_res, this.onReleaseRes);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_bundle_progress, this.onCheckBundle);

        // 存储、定时、加解密
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_storage_add, this.onStorageAdd);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_storage_clear, this.onStorageClear);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_timer_toggle, this.onToggleTimer);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_crypt_test, this.onCryptTest);

        // 音频、多语言、弹窗
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_music_vol, this.onCycleMusicVolume);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_effect_vol, this.onCycleEffectVolume);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_lang, this.onToggleLang);
        this.bindNodeClickHandler(NodePaths.ExampleSubScenePrefab.btn_open_panel, () => {
            app.ui.openPanel(ResPaths.ExampleBundle.ExamplePanelPrefab);
        });

        this.addListen(FrameEnumEventMsgID.LangChange, this.refreshLangTitle);
        this.refreshLangTitle();

        const savedCount = app.storage.getNumber("example_counter");
        this.setOutput(
            "欢迎来到异步资源与框架能力实验室！\n" +
            "点击左侧按钮体验各项 Core Manager 能力。\n\n" +
            `当前持久化计数: ${savedCount}\n` +
            `音乐音量: ${app.audio.getMusicVolume()} | 音效音量: ${app.audio.getEffectVolume()}\n` +
            `当前语言: ${app.language.lang || "zh"}`
        );
    }

    protected onDestroy(): void {
        this.stopTimer();
        this.clearRemoteCountdown();
    }

    private async onLoadJson() {
        this.clearRemoteCountdown();
        const reqId = ++this.loadReqId;
        this.setOutput("正在异步加载 JSON (app.res.GetJson)...");
        try {
            const data = await app.res.GetJson(ResPaths.ExampleBundle.Demo_configJson);
            if (!this.isValid || reqId !== this.loadReqId) return;
            app.log.info("GetJson 加载成功", data);
            this.setOutput(
                "[ResMgr.GetJson 成功]\n" +
                `路径: ${ResPaths.ExampleBundle.Demo_configJson}\n` +
                JSON.stringify(data, null, 2)
            );
        } catch (err) {
            if (!this.isValid || reqId !== this.loadReqId) return;
            this.setOutput("[ResMgr.GetJson 失败]\n" + String(err));
        }
    }

    private async onLoadText() {
        this.clearRemoteCountdown();
        const reqId = ++this.loadReqId;
        this.setOutput("正在异步加载文本 (app.res.GetText)...");
        try {
            const text = await app.res.GetText(ResPaths.ExampleBundle.Demo_noteTxt);
            if (!this.isValid || reqId !== this.loadReqId) return;
            app.log.info("GetText 加载成功", text);
            this.setOutput(
                "[ResMgr.GetText 成功]\n" +
                `路径: ${ResPaths.ExampleBundle.Demo_noteTxt}\n\n` +
                text
            );
        } catch (err) {
            if (!this.isValid || reqId !== this.loadReqId) return;
            this.setOutput("[ResMgr.GetText 失败]\n" + String(err));
        }
    }

    private async onLoadDir() {
        this.clearRemoteCountdown();
        const reqId = ++this.loadReqId;
        this.setOutput("正在批量加载目录 (app.res.loadResDir)...");
        try {
            const assets = await app.res.loadResDir("ExampleBundle/Res");
            if (!this.isValid || reqId !== this.loadReqId) return;
            const summary = assets.map((a, idx) => `${idx + 1}. ${a.name || "(unnamed)"}`).join("\n");
            this.setOutput(
                `[ResMgr.loadResDir 成功] 共加载 ${assets.length} 个资源:\n` +
                summary
            );
        } catch (err) {
            if (!this.isValid || reqId !== this.loadReqId) return;
            this.setOutput("[ResMgr.loadResDir 失败]\n" + String(err));
        }
    }

    private async onLoadPrefab() {
        this.clearRemoteCountdown();
        const reqId = ++this.loadReqId;
        this.setOutput("正在异步加载并实例化预制体 (app.res.GetPrefabNode)...");
        try {
            const node = await app.res.GetPrefabNode(ResPaths.ExampleBundle.ExampleItemPrefab);
            if (!this.isValid || reqId !== this.loadReqId) {
                node.destroy();
                return;
            }
            const slot = this.getChild(NodePaths.ExampleSubScenePrefab.preview_slot);
            slot.removeAllChildren();
            const count = ++this.prefabCounter;
            node.getComponent(ExampleItem)?.setData(
                `异步预制体 #${count}`,
                `由 ResMgr.GetPrefabNode 异步加载于 ${Time.getNowSeconds()}`
            );
            slot.addChild(node);
            this.setOutput(
                "[ResMgr.GetPrefabNode 成功]\n" +
                `已实例化第 ${count} 次并挂载到下方 preview_slot`
            );
        } catch (err) {
            if (!this.isValid || reqId !== this.loadReqId) return;
            this.setOutput("[ResMgr.GetPrefabNode 失败]\n" + String(err));
        }
    }

    /**
     * 模拟节点异步远程加载资源耗时 5 秒后挂载：
     * - 正常等待 5 秒：成功挂载到 preview_slot
     * - 5 秒内重复点击或其他加载触发：旧请求返回时因 reqId 过期自动销毁并丢弃
     * - 5 秒内切换场景：旧场景节点已销毁，回调检测到 isValid === false 后安全丢弃并在控制台记录
     */
    private async onRemoteLoad5s() {
        this.clearRemoteCountdown();
        const reqId = ++this.loadReqId;
        const slot = this.getChild(NodePaths.ExampleSubScenePrefab.preview_slot);
        slot.removeAllChildren();

        const totalSec = 5;
        let remain = totalSec;
        const renderProgress = () => {
            this.setOutput(
                `[模拟远程异步加载 #${reqId}] 预计耗时 ${totalSec} 秒，剩余 ${remain} 秒...\n` +
                "• 保持当前页面：5 秒后自动挂载到下方 preview_slot\n" +
                "• 5 秒内再次点击：测试并发竞态（旧请求将被丢弃）\n" +
                "• 5 秒内切换场景：测试销毁节点后的过期挂载拦截（看控制台）"
            );
        };
        renderProgress();
        app.log.info(`[Remote5s] 开始模拟远程加载请求 #${reqId}（预计 5 秒后返回）`);

        this.remoteCountdownTimer = setInterval(() => {
            remain--;
            if (remain <= 0 || !isValid(this.node, true) || reqId !== this.loadReqId) {
                this.clearRemoteCountdown();
                return;
            }
            renderProgress();
        }, 1000);

        try {
            // 模拟 5 秒远程网络延迟后再完成异步资源准备
            await this.delay(totalSec * 1000);
            const node = await app.res.GetPrefabNode(ResPaths.ExampleBundle.ExampleItemPrefab);

            // 关键保护 1：宿主场景/挂载槽已销毁，必须销毁新实例并中止挂载
            if (!isValid(this.node, true) || !isValid(slot, true)) {
                node.destroy();
                app.log.warn(`[Remote5s] 请求 #${reqId} 在 5 秒后返回，但目标节点已销毁，已拦截过期挂载`);
                return;
            }

            // 关键保护 2：已有更新的加载请求，丢弃过期结果，防止慢请求覆盖快请求
            if (reqId !== this.loadReqId) {
                node.destroy();
                app.log.warn(`[Remote5s] 请求 #${reqId} 在 5 秒后返回，已被新请求 #${this.loadReqId} 覆盖，已丢弃`);
                return;
            }

            this.clearRemoteCountdown();
            slot.removeAllChildren();
            node.getComponent(ExampleItem)?.setData(
                `5s 远程资源 #${reqId}`,
                `模拟远程加载 5 秒后挂载成功 (${Time.getNowSeconds()})`
            );
            slot.addChild(node);
            app.log.info(`[Remote5s] 请求 #${reqId} 5 秒后成功挂载到 preview_slot`);
            app.ui.showTips(`远程资源 #${reqId} 挂载成功`);
            this.setOutput(
                `[模拟远程异步加载 #${reqId} 成功]\n` +
                "历经 5 秒异步加载，节点校验 isValid 与版本号通过，已挂载到下方 preview_slot。"
            );
        } catch (err) {
            if (!isValid(this.node, true) || reqId !== this.loadReqId) return;
            this.clearRemoteCountdown();
            this.setOutput(`[模拟远程异步加载 #${reqId} 失败]\n` + String(err));
        }
    }

    /**
     * 一键演示：创建临时宿主节点 -> 发起 5 秒异步远程加载 -> 第 2 秒主动销毁宿主节点 -> 第 5 秒返回时安全拦截挂载
     */
    private async onRemoteLoad5sThenDestroy() {
        this.clearRemoteCountdown();
        const reqId = ++this.loadReqId;
        const slot = this.getChild(NodePaths.ExampleSubScenePrefab.preview_slot);
        slot.removeAllChildren();

        const tempHost = new Node(`TempRemoteHost_${reqId}`);
        slot.addChild(tempHost);

        let elapsed = 0;
        const renderState = () => {
            const destroyedText = isValid(tempHost, true)
                ? "临时宿主节点存活中（第 2 秒将主动 destroy）"
                : "临时宿主节点已于第 2 秒销毁（isValid = false），等待第 5 秒回调...";
            this.setOutput(
                `[5s 远程加载 + 2s 毁节点演练 #${reqId}] 已耗时 ${elapsed}/5 秒\n` +
                destroyedText
            );
        };
        renderState();
        app.log.info(`[Remote5sDestroy] 请求 #${reqId} 创建临时宿主节点并开始 5 秒远程加载`);

        this.remoteCountdownTimer = setInterval(() => {
            elapsed++;
            if (elapsed === 2 && isValid(tempHost, true)) {
                tempHost.destroy();
                app.log.warn(`[Remote5sDestroy] 请求 #${reqId} 第 2 秒主动销毁临时宿主节点`);
            }
            if (elapsed >= 5 || !isValid(this.node, true) || reqId !== this.loadReqId) {
                this.clearRemoteCountdown();
                return;
            }
            renderState();
        }, 1000);

        try {
            await this.delay(5000);
            const node = await app.res.GetPrefabNode(ResPaths.ExampleBundle.ExampleItemPrefab);

            // 检查临时宿主节点是否已销毁
            if (!isValid(tempHost, true)) {
                node.destroy();
                app.log.warn(`[Remote5sDestroy] 请求 #${reqId} 第 5 秒返回，检测到临时宿主节点已销毁，已销毁实例并阻止挂载`);
                if (isValid(this.node, true) && reqId === this.loadReqId) {
                    this.clearRemoteCountdown();
                    this.setOutput(
                        `[过期挂载拦截成功 #${reqId}]\n` +
                        "• 第 0 秒：创建临时宿主节点并启动 5 秒远程异步加载\n" +
                        "• 第 2 秒：临时宿主节点被销毁 (isValid = false)\n" +
                        "• 第 5 秒：异步资源返回，校验失败 -> 已销毁新实例并阻止挂载，无异常报错！"
                    );
                    app.ui.showTips("第 5 秒回调已安全拦截过期挂载");
                }
                return;
            }

            tempHost.addChild(node);
        } catch (err) {
            if (!isValid(this.node, true) || reqId !== this.loadReqId) return;
            this.clearRemoteCountdown();
            this.setOutput(`[演练失败 #${reqId}]\n` + String(err));
        }
    }

    private delay(ms: number): Promise<void> {
        return new Promise((resolve) => setTimeout(resolve, ms));
    }

    private clearRemoteCountdown() {
        if (this.remoteCountdownTimer !== null) {
            clearInterval(this.remoteCountdownTimer);
            this.remoteCountdownTimer = null;
        }
    }

    private onReleaseRes() {
        app.res.releaseRes(ResPaths.ExampleBundle.Demo_configJson);
        app.ui.showTips("已释放 Demo_configJson 缓存");
        this.setOutput(
            "[ResMgr.releaseRes 已调用]\n" +
            `已释放: ${ResPaths.ExampleBundle.Demo_configJson}\n` +
            "再次点击「异步加载 JSON」将重新从分包加载。"
        );
    }

    private async onCheckBundle() {
        this.clearRemoteCountdown();
        const reqId = ++this.loadReqId;
        const progressLogs: string[] = [];
        this.setOutput("正在获取分包 (app.bundle.getBundle)...");
        try {
            const bundle = await app.bundle.getBundle("ExampleBundle", (p) => {
                progressLogs.push(`${Math.round(p * 100)}%`);
            });
            if (!this.isValid || reqId !== this.loadReqId) return;
            const total = bundle.getDirWithPath("").length;
            this.setOutput(
                "[BundleMgr.getBundle 成功]\n" +
                `分包名称: ${bundle.name}\n` +
                `分包内资源总数: ${total}\n` +
                `本次进度回调: ${progressLogs.length ? progressLogs.join(" -> ") : "分包已缓存，直接命中"}`
            );
        } catch (err) {
            if (!this.isValid || reqId !== this.loadReqId) return;
            this.setOutput("[BundleMgr.getBundle 失败]\n" + String(err));
        }
    }

    private onStorageAdd() {
        const nextCount = app.storage.getNumber("example_counter") + 1;
        const profile = { count: nextCount, updatedAt: Time.getNowSeconds() };
        app.storage.setData("example_counter", nextCount);
        app.storage.setData("example_profile", profile);

        const readBack = app.storage.getJson("example_profile");
        this.setOutput(
            "[StorageMgr AES 加密存储]\n" +
            `example_counter = ${app.storage.getNumber("example_counter")}\n` +
            `example_profile = ${JSON.stringify(readBack)}\n` +
            "刷新浏览器后数值仍会保留。"
        );
    }

    private onStorageClear() {
        app.storage.removeData("example_counter");
        app.storage.removeData("example_profile");
        app.ui.showTips("已清除示例本地存储");
        this.setOutput(
            "[StorageMgr.removeData 已执行]\n" +
            `当前 example_counter = ${app.storage.getNumber("example_counter")}`
        );
    }

    private onToggleTimer() {
        if (this.timerId !== null) {
            this.stopTimer();
            this.setOutput("[TimerMgr] 已手动取消定时任务 (removeTimer)");
            return;
        }
        this.timerRemain = 10;
        this.setOutput(`[TimerMgr] 倒计时已启动：剩余 ${this.timerRemain} 秒（再次点击可取消）`);
        this.timerId = app.timer.addTimer({
            interval: 1,
            repeat: 10,
            thisObject: this,
            handler: () => {
                if (!this.isValid) {
                    this.stopTimer();
                    return;
                }
                this.timerRemain--;
                if (this.timerRemain <= 0) {
                    this.timerId = null;
                    this.setOutput("[TimerMgr] 倒计时结束，任务已自动移除！");
                    app.ui.showTips("定时任务完成");
                } else {
                    this.setOutput(`[TimerMgr] 倒计时运行中：剩余 ${this.timerRemain} 秒`);
                }
            }
        });
    }

    private stopTimer() {
        if (this.timerId !== null) {
            app.timer.removeTimer(this.timerId);
            this.timerId = null;
        }
    }

    private onCryptTest() {
        const plain = "Hello CCF @" + Time.getNowSeconds();
        const key = "demo-secret";
        const cipher = Crypt.strEncrypt(plain, key);
        const decrypted = Crypt.strDecrypt(cipher, key);
        const md5Val = Crypt.md5(plain);
        this.setOutput(
            "[Crypt 加解密测试]\n" +
            `原文: ${plain}\n` +
            `AES 密文: ${cipher.slice(0, 44)}...\n` +
            `解密还原: ${decrypted}\n` +
            `MD5: ${md5Val}`
        );
    }

    private onCycleMusicVolume() {
        const cur = app.audio.getMusicVolume();
        const next = cur >= 0.99 ? 0 : (cur < 0.49 ? 0.5 : 1);
        app.audio.setMusicVolume(next);
        this.setOutput(
            `[AudioMgr] 音乐音量已切换为 ${Math.round(next * 100)}%\n` +
            "该设置已通过 StorageMgr 自动持久化。"
        );
    }

    private onCycleEffectVolume() {
        const cur = app.audio.getEffectVolume();
        const next = cur >= 0.99 ? 0 : (cur < 0.49 ? 0.5 : 1);
        app.audio.setEffectVolume(next);
        this.setOutput(
            `[AudioMgr] 音效音量已切换为 ${Math.round(next * 100)}%\n` +
            "该设置已通过 StorageMgr 自动持久化。"
        );
    }

    private async onToggleLang() {
        const nextLang = app.language.lang === "en" ? "zh" : "en";
        await app.language.loadLanguageData("ExampleBundle", nextLang);
        await app.language.changeLang(nextLang);
        if (!this.isValid) return;
        this.setOutput(
            `[LangMgr] 语言已切换为: ${app.language.getLanguage("example_lang_name", undefined, nextLang)}\n` +
            `标题词条: ${app.language.getLanguage("example_sub_title")}`
        );
    }

    private refreshLangTitle() {
        if (!this.isValid) return;
        const title = app.language.getLanguage("example_sub_title", undefined, "异步资源与框架能力实验室");
        this.getChild(NodePaths.ExampleSubScenePrefab.lbl_title).getComponent(Label).string = title;
    }

    private setOutput(text: string) {
        if (!this.isValid) return;
        this.getChild(NodePaths.ExampleSubScenePrefab.lbl_output).getComponent(Label).string = text;
    }
}
