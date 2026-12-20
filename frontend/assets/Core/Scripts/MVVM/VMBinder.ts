import { Label, Node, NodeEventType, RichText } from "cc";
import { FrameEnumEventMsgID } from "../FrameEnum";
import { ViewModel } from "./ViewModel";

export interface BindLabelOptions {
    /** 多语言模板 Key，支持 {field} 和 {@i18nField} */
    i18nKey?: string;
    /** 备用普通模板 */
    template?: string;
    /** 监听的路径（逗号分隔或 "*"），默认 "*" */
    path?: string;
    /** 若为 true，把 path 对应的值作为语言 Key 翻译 */
    valueIsI18nKey?: boolean;
    /** 兜底文本 */
    defaultText?: string;
}

/**
 * 代码式 MVVM 绑定工具（适合不通过编辑器挂载组件、希望在脚本中声明绑定的场景）
 * 所有绑定在节点触发 NODE_DESTROYED 时自动解除。
 */
export class VMBinder {
    /**
     * 将 Label / RichText 节点绑定到 ViewModel 并自动响应多语言切换
     */
    static bindLabel<T extends Record<string, any>>(
        node: Node,
        vm: ViewModel<T>,
        options: BindLabelOptions = {}
    ): () => void {
        const comp = node.getComponent(Label) || node.getComponent(RichText);
        if (!comp) {
            app.log.err("VMBinder.bindLabel 未找到 Label 或 RichText 组件", node.name);
            return () => { };
        }
        const path = options.path || "*";
        const render = () => {
            if (!node.isValid) return;
            const ctx = vm.rawState;
            if (options.i18nKey) {
                comp.string = app.language.getLanguage(options.i18nKey, ctx, options.defaultText || options.i18nKey);
            } else if (options.valueIsI18nKey) {
                const rawVal = vm.get(path);
                const key = rawVal !== undefined && rawVal !== null ? String(rawVal) : "";
                comp.string = key ? app.language.getLanguage(key, ctx, options.defaultText || key) : (options.defaultText || "");
            } else if (options.template) {
                comp.string = app.language.formatTemplate(options.template, ctx);
            } else {
                const rawVal = vm.get(path);
                comp.string = rawVal !== undefined && rawVal !== null ? String(rawVal) : (options.defaultText || "");
            }
        };

        const token = {};
        const unwatch = vm.watch(path, () => render(), token, true);
        app.event.addListen(FrameEnumEventMsgID.LangChange, render, token);

        const dispose = () => {
            unwatch();
            app.event.removeListen(FrameEnumEventMsgID.LangChange, token);
        };
        node.once(NodeEventType.NODE_DESTROYED, dispose);
        return dispose;
    }

    /**
     * 将节点显隐绑定到 ViewModel 计算条件
     */
    static bindActive<T extends Record<string, any>>(
        node: Node,
        vm: ViewModel<T>,
        path: string,
        predicate: (val: any, state: T) => boolean
    ): () => void {
        const unwatch = vm.watch(
            path,
            (val) => {
                if (!node.isValid) return;
                node.active = Boolean(predicate(val, vm.rawState));
            },
            node,
            true
        );
        node.once(NodeEventType.NODE_DESTROYED, unwatch);
        return unwatch;
    }
}
