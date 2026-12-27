import { ViewModel, VMWatchHandler } from "./ViewModel";

interface PendingWatch {
    path: string;
    handler: VMWatchHandler;
    thisObject?: Object;
    immediate: boolean;
    unsubscribe?: () => void;
    active: boolean;
}

/**
 * 全局 ViewModel 管理器（app.vm）
 * 支持按名称注册/获取 ViewModel，并支持晚绑定（View 先于 ViewModel 注册时自动挂载监听）。
 */
export class VMMgr {
    private constructor() { }
    static readonly instance: VMMgr = new VMMgr();

    private readonly _vms = new Map<string, ViewModel<any>>();
    private readonly _pending = new Map<string, Set<PendingWatch>>();

    /**
     * 创建并注册一个命名 ViewModel
     * 若同名 ViewModel 已存在，则用新实例替换并重新衔接已有晚绑定监听
     */
    create<T extends Record<string, any>>(name: string, initialState: T): ViewModel<T> {
        const vm = new ViewModel<T>(initialState);
        return this.register(name, vm);
    }

    /**
     * 注册已有 ViewModel 实例
     */
    register<T extends Record<string, any>>(name: string, vm: ViewModel<T>): ViewModel<T> {
        this._vms.set(name, vm);
        const pendingSet = this._pending.get(name);
        if (pendingSet && pendingSet.size > 0) {
            for (const item of Array.from(pendingSet)) {
                if (!item.active) {
                    pendingSet.delete(item);
                    continue;
                }
                item.unsubscribe?.();
                item.unsubscribe = vm.watch(item.path, item.handler, item.thisObject, item.immediate);
            }
        }
        return vm;
    }

    /**
     * 获取已注册的 ViewModel
     */
    get<T extends Record<string, any> = Record<string, any>>(name: string): ViewModel<T> | undefined {
        return this._vms.get(name) as ViewModel<T> | undefined;
    }

    /**
     * 判断指定名称的 ViewModel 是否已注册
     */
    has(name: string): boolean {
        return this._vms.has(name);
    }

    /**
     * 注销 ViewModel
     */
    unregister(name: string): void {
        const vm = this._vms.get(name);
        if (vm) {
            vm.clearWatchers();
            this._vms.delete(name);
        }
        const pendingSet = this._pending.get(name);
        if (pendingSet) {
            for (const item of Array.from(pendingSet)) {
                item.unsubscribe = undefined;
            }
        }
    }

    /**
     * 读取指定 ViewModel 的路径值
     */
    getValue(vmName: string, path: string): any {
        return this._vms.get(vmName)?.get(path);
    }

    /**
     * 设置指定 ViewModel 的路径值
     */
    setValue(vmName: string, path: string, value: any): boolean {
        const vm = this._vms.get(vmName);
        if (!vm) {
            return false;
        }
        return vm.set(path, value);
    }

    /**
     * 监听指定名称 ViewModel 的属性变更（支持晚绑定，并在重新注册同名 VM 时自动续订）
     * @returns 取消订阅函数
     */
    watch(
        vmName: string,
        path: string,
        handler: VMWatchHandler,
        thisObject?: Object,
        immediate: boolean = true
    ): () => void {
        const record: PendingWatch = { path, handler, thisObject, immediate, active: true };

        let set = this._pending.get(vmName);
        if (!set) {
            set = new Set();
            this._pending.set(vmName, set);
        }
        set.add(record);

        const vm = this._vms.get(vmName);
        if (vm) {
            record.unsubscribe = vm.watch(path, handler, thisObject, immediate);
        }

        return () => {
            record.active = false;
            record.unsubscribe?.();
            record.unsubscribe = undefined;
            const curSet = this._pending.get(vmName);
            if (curSet) {
                curSet.delete(record);
                if (curSet.size === 0) {
                    this._pending.delete(vmName);
                }
            }
        };
    }
}
