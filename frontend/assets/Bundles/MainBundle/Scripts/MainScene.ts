import { __private, _decorator } from 'cc';
import { ComponentBase } from '../../../Core/Scripts/Components/ComponentBase';
import { NodePaths } from '../../../Core/NodePaths';
import { ResPaths } from '../../../Core/ResPaths';
const { ccclass, property } = _decorator;

@ccclass('MainScene')
export class MainScene extends ComponentBase {

    protected onLoadAfter(): void {
        // app.ui.setBackground(ResPaths.MainBundle.BgPng);
        // 点击"进入示例"按钮进入框架用法示例场景
        this.bindNodeClickHandler(NodePaths.MainScenePrefab.btn_start, () => app.ui.switchScene(ResPaths.ExampleBundle.ExampleScenePrefab));
    }

    start() {

    }

    update(deltaTime: number) {

    }
}
