import { _decorator } from 'cc';
import { NodePaths } from '../../../Core/NodePaths';
import { ResPaths } from '../../../Core/ResPaths';
import { ComponentBase } from '../../../Core/Scripts/Components/ComponentBase';
import { ExampleMsgId } from './ExampleEnum';
const { ccclass } = _decorator;

/**
 * 示例弹窗：
 * 1. EventMgr：点击确定通过 app.event.send 通知场景新增一条数据
 * 2. UIMgr：点击切场景演示 switchScene 会自动关闭所有已打开的弹窗
 * 3. ComponentBase：prefab 根节点下名为 `btn_close` 的直接子节点会自动绑定关闭弹窗，无需手写
 */
@ccclass('ExamplePanel')
export class ExamplePanel extends ComponentBase {

    protected onLoadAfter(): void {
        this.bindNodeClickHandler(NodePaths.ExamplePanelPrefab.btn_confirm, this.onConfirm);
        this.bindNodeClickHandler(NodePaths.ExamplePanelPrefab.btn_goto_sub, this.onGotoSubScene);
    }

    private onConfirm() {
        app.event.send(ExampleMsgId.ItemCreated, "本地示例 " + Date.now() % 10000);
        app.ui.closePanel(this.node.uuid);
    }

    private onGotoSubScene() {
        // 切换场景时 UIMgr 会自动关闭当前弹窗层上的所有面板
        app.ui.switchScene(ResPaths.ExampleBundle.ExampleSubScenePrefab);
    }
}
