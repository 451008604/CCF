import { _decorator } from "cc";
import { EDITOR } from "cc/env";
import { ComponentBase } from "../Components/ComponentBase";
import { FrameEnumEventMsgID } from "../FrameEnum";
import { ViewModel } from "./ViewModel";
const { property } = _decorator;

/**
 * MVVM 声明式绑定组件基类
 * - 自动订阅命名 ViewModel 的路径变更（支持晚绑定）
 * - 可选自动订阅多语言切换事件（FrameEnumEventMsgID.LangChange）
 * - 节点销毁时自动解绑，防止内存泄漏
 */
export abstract class VMBindBase extends ComponentBase {
    @property({ tooltip: "在 app.vm 中注册的 ViewModel 名称；留空则仅响应多语言切换" })
    vmName: string = "";

    @property({ tooltip: "监听的属性路径，如 gold、hero.level、level,gold 或 *" })
    watchPath: string = "*";

    @property({ tooltip: "语言切换时是否自动刷新视图" })
    autoRefreshOnLangChange: boolean = true;

    private _unwatch: (() => void) | null = null;

    protected onLoadAfter(): void {
        if (EDITOR) {
            return;
        }
        if (this.autoRefreshOnLangChange) {
            this.addListen(FrameEnumEventMsgID.LangChange, this.onViewRefresh);
        }
        this.bindVM();
    }

    protected onDestroy(): void {
        this.unbindVM();
    }

    /**
     * 重新绑定 ViewModel（运行时动态修改 vmName / watchPath 后可调用）
     */
    public rebind(vmName?: string, watchPath?: string): void {
        if (vmName !== undefined) {
            this.vmName = vmName;
        }
        if (watchPath !== undefined) {
            this.watchPath = watchPath;
        }
        this.unbindVM();
        this.bindVM();
    }

    protected getViewModel(): ViewModel<any> | undefined {
        return this.vmName ? app.vm.get(this.vmName) : undefined;
    }

    private bindVM(): void {
        if (this.vmName) {
            this._unwatch = app.vm.watch(
                this.vmName,
                this.watchPath || "*",
                (newVal, oldVal, path) => {
                    if (!this.isValid) return;
                    this.onViewUpdate(newVal, oldVal, path);
                },
                this,
                true
            );
        } else {
            this.onViewRefresh();
        }
    }

    private unbindVM(): void {
        if (this._unwatch) {
            this._unwatch();
            this._unwatch = null;
        }
    }

    /**
     * 语言切换或手动刷新时调用
     */
    protected onViewRefresh(): void {
        if (!this.isValid) {
            return;
        }
        const val = this.vmName ? app.vm.getValue(this.vmName, this.watchPath || "*") : undefined;
        this.onViewUpdate(val, val, this.watchPath || "*");
    }

    /**
     * 子类实现：根据最新数据与当前语言刷新 UI
     */
    protected abstract onViewUpdate(newVal: any, oldVal: any, path: string): void;
}
