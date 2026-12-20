import { _decorator, Label } from 'cc';
import { NodePaths } from '../../../Core/NodePaths';
import { ComponentBase } from '../../../Core/Scripts/Components/ComponentBase';
const { ccclass } = _decorator;

/**
 * 示例列表项：演示通过 NodePaths 常量访问子节点
 */
@ccclass('ExampleItem')
export class ExampleItem extends ComponentBase {

    /**
     * 设置列表项内容
     * @param title 标题
     * @param desc 描述
     */
    setData(title: string, desc: string) {
        this.getChild(NodePaths.ExampleItemPrefab.lbl_title).getComponent(Label).string = title;
        this.getChild(NodePaths.ExampleItemPrefab.lbl_desc).getComponent(Label).string = desc;
    }
}
