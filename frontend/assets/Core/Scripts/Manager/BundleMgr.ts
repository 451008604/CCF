import { _decorator, AssetManager, assetManager } from 'cc';

/**
 * 分包管理器
 */
export class BundleMgr {
    private constructor() { }
    static readonly instance: BundleMgr = new BundleMgr();

    // 同一分包只允许一个加载任务，避免并发请求重复下载和扫描资源。
    private loadingBundles = new Map<string, {
        promise: Promise<AssetManager.Bundle>;
        progressListeners: Set<(progress: number) => void>;
    }>();

    /**
     * 自动加载并获取指定分包
     * @param nameOrUrl 分包名称或者URL
     * @param onProgress 进度回调函数
     */
    async getBundle(nameOrUrl: string, onProgress?: (progress: number) => void) {
        let task = this.loadingBundles.get(nameOrUrl);
        if (!task) {
            const bundle = assetManager.getBundle(nameOrUrl);
            if (bundle) {
                return bundle;
            }

            const progressListeners = new Set<(progress: number) => void>();
            const progress = (value: number) => {
                // 显式复制 Set，避免 Web 构建把展开语法转换成数组拼接。
                for (const listener of Array.from(progressListeners)) {
                    listener(value);
                }
            };

            const promise = (async () => {
                try {
                    const loadedBundle = await this.loadBundle(nameOrUrl);
                    await this.loadAssetsWithProgress(loadedBundle, progress);
                    return loadedBundle;
                } finally {
                    this.loadingBundles.delete(nameOrUrl);
                }
            })();

            task = { promise, progressListeners };
            this.loadingBundles.set(nameOrUrl, task);
        }

        if (onProgress) {
            task.progressListeners.add(onProgress);
        }

        try {
            const loadedBundle = await task.promise;
            // 放在共享任务之外，避免语言管理器内部再次请求同一分包时形成循环等待。
            await app.language.loadLanguageData(nameOrUrl);
            return loadedBundle;
        } catch (error) {
            app.log.err(`分包${nameOrUrl}加载失败`, error);
            throw error;
        } finally {
            if (onProgress) {
                task.progressListeners.delete(onProgress);
            }
        }
    }

    /**
     * 加载指定分包
     * @param nameOrUrl 分包名称或者URL
     * @returns 加载完成后的Promise
     */
    private loadBundle(nameOrUrl: string) {
        return new Promise<AssetManager.Bundle>((resolve, reject) => {
            assetManager.loadBundle(nameOrUrl, (err, loadedBundle) => {
                if (err) {
                    reject(err);
                } else {
                    resolve(loadedBundle);
                }
            });
        });
    }

    /**
     * 加载分包中的资源并返回加载进度
     * @param loadedBundle 已加载的分包
     * @param onProgress 加载进度回调函数
     * @returns 加载完成后的Promise
     */
    private loadAssetsWithProgress(loadedBundle: AssetManager.Bundle, onProgress: (progress: number) => void) {
        return new Promise<void>((resolve, reject) => {
            const assets = loadedBundle.getDirWithPath('');
            const totalAssets = assets.length;
            let loadedAssets = 0;
            let settled = false;

            if (totalAssets == 0) {
                onProgress(1);
                resolve();
                return;
            }

            assets.forEach((assets) => {
                loadedBundle.load(assets.path, (err) => {
                    // 失败后忽略其他并发加载的回调，避免重复通知和二次 settle。
                    if (settled) {
                        return;
                    }

                    if (err) {
                        settled = true;
                        reject(err);
                        return;
                    }

                    loadedAssets++;
                    onProgress(loadedAssets / totalAssets);

                    if (loadedAssets == totalAssets) {
                        settled = true;
                        resolve();
                    }
                });
            });
        });
    }
}
