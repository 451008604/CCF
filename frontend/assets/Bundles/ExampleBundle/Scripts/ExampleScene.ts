import { _decorator, color, instantiate, Label, Prefab } from 'cc';
import { NodePaths } from '../../../Core/NodePaths';
import { ResPaths } from '../../../Core/ResPaths';
import { ComponentBase } from '../../../Core/Scripts/Components/ComponentBase';
import { FrameEnumEventMsgID, FrameEnumTipsPosition } from '../../../Core/Scripts/FrameEnum';
import { ServiceType } from '../../../NetWork/shared/protocols/serviceProto';
import { ExampleItem } from './ExampleItem';
import { ExampleMsgId } from './ExampleEnum';
const { ccclass } = _decorator;

/**
 * 框架用法示例场景（列表与通信页）。演示：
 * 1. ComponentBase 生命周期：onLoadAfter、bindNodeClickHandler、addListen（节点销毁自动清理监听）
 * 2. UIMgr：switchScene 多场景切换、openPanel 弹窗、showTips 多位置/样式提示
 * 3. ResMgr：loadRes 异步加载预制体并实例化列表项（带竞态版本号保护）
 * 4. EventMgr：接收弹窗发送的自定义事件
 * 5. LangMgr：changeLang 切换中英文并响应 LangChange 事件
 * 6. LogMgr：统一 info / warn / err 日志输出
 * 7. NetWorkMgr：TSRPC 调用 RoomList，并处理服务器 RoomUpdate 通知
 */
@ccclass('ExampleScene')
export class ExampleScene extends ComponentBase {
    private refreshVersion = 0;
    private tipsIndex = 0;

    protected onLoadAfter(): void {
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_back, () => {
            app.ui.switchScene(ResPaths.MainBundle.MainScenePrefab);
        });
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_mvvm_scene, () => {
            app.ui.switchScene(ResPaths.ExampleBundle.ExampleMVVMScenePrefab);
        });
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_sub_scene, () => {
            app.ui.switchScene(ResPaths.ExampleBundle.ExampleSubScenePrefab);
        });
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_refresh, this.refresh);
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_create, () => {
            app.ui.openPanel(ResPaths.ExampleBundle.ExamplePanelPrefab);
        });
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_tips, this.onShowTips);
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_lang, this.onToggleLang);
        this.bindNodeClickHandler(NodePaths.ExampleScenePrefab.btn_log, this.onTestLog);

        this.addListen(ExampleMsgId.ItemCreated, this.onItemCreated);
        this.addListen(FrameEnumEventMsgID.LangChange, this.refreshLangUI);

        this.refreshLangUI();
        this.refresh();
    }

    /** 服务器消息通知 */
    protected netWorkHandler(msgId: keyof ServiceType['msg'], msgBody: ServiceType['msg'][keyof ServiceType['msg']]): void {
        if (msgId === "RoomUpdate") {
            this.refresh();
        }
    }

    /** 刷新列表：优先请求服务器房间列表，失败时回退到本地示例数据 */
    async refresh() {
        const version = ++this.refreshVersion;
        const listNode = this.getChild(NodePaths.ExampleScenePrefab.list);
        listNode.removeAllChildren();
        this.setStatus("正在刷新列表 (TSRPC RoomList)...");

        try {
            const client = await app.network.client();
            if (!this.isValid || version !== this.refreshVersion) return;
            if (!client) {
                app.ui.showTips("未连接服务器，展示本地数据");
                await this.showMockData(version);
                return;
            }
            const ret = await client.callApi("RoomList", {});
            if (!this.isValid || version !== this.refreshVersion) return;
            if (ret.isSucc) {
                if (ret.res.roomList.length === 0) {
                    this.setStatus("服务器返回 0 个房间，补充本地示例数据");
                    await this.showMockData(version);
                } else {
                    for (const room of ret.res.roomList) {
                        await this.addItem("房间 " + room.roomId, Object.keys(room.users).length + "/" + room.peopleNum, version);
                    }
                    if (this.isValid && version === this.refreshVersion) {
                        this.setStatus(`已加载 ${ret.res.roomList.length} 个服务器房间`);
                    }
                }
            } else {
                app.ui.showTips(ret.err.message);
                await this.showMockData(version);
            }
        } catch (error) {
            if (!this.isValid || version !== this.refreshVersion) return;
            app.log.err("刷新示例列表失败", error);
            await this.showMockData(version);
        }
    }

    private async showMockData(version: number) {
        if (!this.isValid || version !== this.refreshVersion) return;
        this.getChild(NodePaths.ExampleScenePrefab.list).removeAllChildren();
        for (let i = 1; i <= 3; i++) {
            await this.addItem("本地示例 " + i, "mock 数据（未连接后端时的回退展示）", version);
        }
        if (this.isValid && version === this.refreshVersion) {
            this.setStatus("当前展示本地 mock 数据 | 语言: " + (app.language.lang || "zh"));
        }
    }

    private async addItem(title: string, desc: string, expectedVersion?: number) {
        const prefab = await app.res.loadRes<Prefab>(ResPaths.ExampleBundle.ExampleItemPrefab);
        if (!this.isValid) return;
        if (expectedVersion !== undefined && expectedVersion !== this.refreshVersion) return;
        const item = instantiate(prefab);
        item.getComponent(ExampleItem).setData(title, desc);
        this.getChild(NodePaths.ExampleScenePrefab.list).addChild(item);
    }

    private onItemCreated(name: string) {
        this.addItem(name, "由弹窗通过 EventMgr 创建");
        this.setStatus(`收到 EventMgr 事件：新增「${name}」`);
    }

    private onShowTips() {
        const presets = [
            { pos: FrameEnumTipsPosition.TOP, label: "顶部提示 (TOP)", bg: color(41, 128, 185, 235) },
            { pos: FrameEnumTipsPosition.CENTER, label: "居中提示 (CENTER)", bg: color(39, 174, 96, 235) },
            { pos: FrameEnumTipsPosition.BOTTOM, label: "底部提示 (BOTTOM)", bg: color(192, 57, 43, 235) },
        ];
        const cur = presets[this.tipsIndex % presets.length];
        this.tipsIndex++;
        app.ui.showTips(cur.label, { gravity: cur.pos, duration: 1.2, bg_color: cur.bg });
        this.setStatus("已触发 UIMgr.showTips：" + cur.label);
    }

    private async onToggleLang() {
        const nextLang = app.language.lang === "en" ? "zh" : "en";
        await app.language.loadLanguageData("ExampleBundle", nextLang);
        await app.language.changeLang(nextLang);
        if (!this.isValid) return;
        app.ui.showTips("当前语言: " + app.language.getLanguage("example_lang_name", undefined, nextLang));
    }

    private refreshLangUI() {
        if (!this.isValid) return;
        const title = app.language.getLanguage("example_title", undefined, "CCF 框架示例 - 列表与通信");
        const langName = app.language.getLanguage("example_lang_name", undefined, app.language.lang || "zh");
        this.getChild(NodePaths.ExampleScenePrefab.lbl_title).getComponent(Label).string = title;
        this.setStatus(`当前语言: ${langName}（支持 LangMgr.changeLang 动态切换）`);
    }

    private onTestLog() {
        app.log.info("ExampleScene 测试 info 日志", { time: Date.now() });
        app.log.warn("ExampleScene 测试 warn 日志");
        app.log.err("ExampleScene 测试 err 日志（仅用于演示输出格式）");
        app.ui.showTips("已输出 info / warn / err 日志，请查看控制台");
        this.setStatus("已通过 LogMgr 输出 3 级彩色日志到控制台");
    }

    private setStatus(text: string) {
        if (!this.isValid) return;
        this.getChild(NodePaths.ExampleScenePrefab.lbl_status).getComponent(Label).string = text;
    }
}
