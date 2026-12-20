import { _decorator, Node } from "cc";
import { VMBindBase } from "./VMBindBase";
const { ccclass, property } = _decorator;

/**
 * MVVM 节点显隐绑定组件
 * 根据 ViewModel 指定路径的值与条件（truthy/falsy/==/!=/>/>=/</<=）自动切换节点 active。
 *
 * 注意：若将本组件直接挂载在需要切换显隐的节点上，Prefab 中该节点初始 active 需保持为 true，
 * 以便 onLoad 执行绑定后立即根据 ViewModel 初始值设置显隐；或挂载在常驻父节点上并指定 targetNode。
 */
@ccclass("VMNodeActive")
export class VMNodeActive extends VMBindBase {
    @property({ type: Node, tooltip: "目标节点（留空则控制当前节点自身）" })
    targetNode: Node | null = null;

    @property({ tooltip: "比较运算符：truthy | falsy | == | != | > | >= | < | <=" })
    compareOp: string = "truthy";

    @property({ tooltip: "比较目标值（数值/布尔/字符串，truthy 与 falsy 无需填写）" })
    compareValue: string = "";

    @property({ tooltip: "是否对判断结果取反" })
    invert: boolean = false;

    protected onLoadAfter(): void {
        // 显隐通常与语言无关，默认不因语言切换重复计算（若业务需要可在 Inspector 开启）
        this.autoRefreshOnLangChange = false;
        super.onLoadAfter();
    }

    protected onViewUpdate(newVal: any): void {
        const target = this.targetNode || this.node;
        if (!target || !target.isValid) {
            return;
        }
        const matched = this.evaluate(newVal);
        target.active = this.invert ? !matched : matched;
    }

    private evaluate(val: any): boolean {
        const op = (this.compareOp || "truthy").trim().toLowerCase();
        if (op === "truthy") return Boolean(val);
        if (op === "falsy") return !Boolean(val);

        const target = this.parseCompareValue(this.compareValue, typeof val);
        switch (op) {
            case "==":
            case "===":
                return val === target;
            case "!=":
            case "!==":
                return val !== target;
            case ">":
                return Number(val) > Number(target);
            case ">=":
                return Number(val) >= Number(target);
            case "<":
                return Number(val) < Number(target);
            case "<=":
                return Number(val) <= Number(target);
            default:
                return Boolean(val);
        }
    }

    private parseCompareValue(raw: string, actualType: string): any {
        if (actualType === "number") {
            const n = Number(raw);
            return isNaN(n) ? raw : n;
        }
        if (actualType === "boolean") {
            return raw === "true" || raw === "1";
        }
        return raw;
    }
}
