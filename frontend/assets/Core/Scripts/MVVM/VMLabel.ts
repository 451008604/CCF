import { _decorator, Label, RichText } from "cc";
import { VMBindBase } from "./VMBindBase";
const { ccclass, property } = _decorator;

/**
 * 支持多语言切换的 MVVM 文本绑定组件（兼容 Label / RichText）
 *
 * 支持四种常用模式：
 * 1. 多语言模板 + VM 插值：配置 `i18nKey` + `vmName`，如 zh.json 中 `"角色：{heroName} Lv.{level} 状态：{@statusKey}"`
 * 2. 纯多语言静态文本：`vmName` 留空，只填 `i18nKey`（语言切换自动更新）
 * 3. VM 动态多语言键：`valueIsI18nKey = true`，将 watchPath 对应的值作为语言键翻译
 * 4. 普通数据绑定/模板：`i18nKey` 留空，直接显示字段值或按 `template` 插值
 */
@ccclass("VMLabel")
export class VMLabel extends VMBindBase {
    @property({ tooltip: "多语言模板 Key（在 i18n JSON 中定义，支持 {field} 与 {@i18nField} 插值）" })
    i18nKey: string = "";

    @property({ tooltip: "未使用 i18nKey 时的备用文本模板，如 Gold: {gold}" })
    template: string = "";

    @property({ tooltip: "若为 true，将 watchPath 读到的字符串值当作多语言 Key 进行翻译" })
    valueIsI18nKey: boolean = false;

    @property({ tooltip: "词条或数据缺失时的兜底显示文本" })
    defaultText: string = "";

    private _textComp: Label | RichText | null = null;

    protected onViewUpdate(newVal: any): void {
        if (!this._textComp) {
            this._textComp = this.getComponent(Label) || this.getComponent(RichText);
            if (!this._textComp) {
                app.log.err("VMLabel 未找到 Label 或 RichText 组件", this.node.name);
                return;
            }
        }

        const vm = this.getViewModel();
        const context = vm ? vm.rawState : undefined;
        let text = "";

        if (this.i18nKey) {
            text = app.language.getLanguage(this.i18nKey, context, this.defaultText || this.i18nKey);
        } else if (this.valueIsI18nKey) {
            const key = newVal !== undefined && newVal !== null ? String(newVal) : "";
            text = key ? app.language.getLanguage(key, context, this.defaultText || key) : this.defaultText;
        } else if (this.template) {
            text = app.language.formatTemplate(this.template, context);
        } else if (newVal !== undefined && newVal !== null) {
            text = typeof newVal === "object" ? JSON.stringify(newVal) : String(newVal);
        } else {
            text = this.defaultText;
        }

        this._textComp.string = text;
    }
}
