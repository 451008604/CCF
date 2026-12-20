import { _decorator } from 'cc';
import { NodePaths } from '../../../Core/NodePaths';
import { ResPaths } from '../../../Core/ResPaths';
import { ComponentBase } from '../../../Core/Scripts/Components/ComponentBase';
import { ViewModel, VMBinder } from '../../../Core/Scripts/MVVM';
const { ccclass } = _decorator;

interface HeroVMState {
    heroName: string;
    level: number;
    gold: number;
    hp: number;
    isVip: boolean;
    roleKey: string;
    statusKey: string;
}

const HERO_VM_NAME = "example_hero";
const ROLE_KEYS = ["mvvm_role_warrior", "mvvm_role_mage", "mvvm_role_archer"];
const STATUS_KEYS = ["mvvm_status_online", "mvvm_status_battle", "mvvm_status_rest"];

function createDefaultHeroState(): HeroVMState {
    return {
        heroName: "Antigravity",
        level: 1,
        gold: 500,
        hp: 80,
        isVip: false,
        roleKey: ROLE_KEYS[0],
        statusKey: STATUS_KEYS[0],
    };
}

/**
 * MVVM + 多语言联动示例场景。
 * 演示：
 * 1. ViewModel + app.vm 命名注册与跨场景状态保持
 * 2. 编辑器声明式绑定：VMLabel（多语言模板 + {field} + {@i18nKey} 嵌套翻译）、VMNodeActive（条件显隐）
 * 3. 代码式绑定：VMBinder.bindLabel（节点销毁自动解绑）
 * 4. 语言切换（app.language.changeLang）与数据变更实时联动，零手动刷新 Label 代码
 */
@ccclass('ExampleMVVMScene')
export class ExampleMVVMScene extends ComponentBase {
    private vm!: ViewModel<HeroVMState>;

    protected onLoadAfter(): void {
        // 复用或创建命名 ViewModel（切出再切回可保留状态）
        this.vm = app.vm.get<HeroVMState>(HERO_VM_NAME)
            || app.vm.create<HeroVMState>(HERO_VM_NAME, createDefaultHeroState());

        // 演示代码式绑定（节点销毁时自动解绑，同时响应数据与语言变化）
        VMBinder.bindLabel(this.getChild(NodePaths.ExampleMVVMScenePrefab.lbl_code_bind), this.vm, {
            path: "heroName,gold,statusKey",
            i18nKey: "mvvm_code_bind",
        });

        // 导航
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_back, () => {
            app.ui.switchScene(ResPaths.ExampleBundle.ExampleScenePrefab);
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_home, () => {
            app.ui.switchScene(ResPaths.MainBundle.MainScenePrefab);
        });

        // 以下所有按钮仅修改 vm.state，不操作任何 Label 或节点显隐
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_level_up, () => {
            this.vm.state.level += 1;
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_add_gold, () => {
            this.vm.state.gold += 100;
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_damage, () => {
            this.vm.state.hp = Math.max(0, this.vm.state.hp - 25);
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_heal, () => {
            this.vm.state.hp = 100;
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_role, () => {
            const idx = ROLE_KEYS.indexOf(this.vm.state.roleKey);
            this.vm.state.roleKey = ROLE_KEYS[(idx + 1) % ROLE_KEYS.length];
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_status, () => {
            const idx = STATUS_KEYS.indexOf(this.vm.state.statusKey);
            this.vm.state.statusKey = STATUS_KEYS[(idx + 1) % STATUS_KEYS.length];
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_vip, () => {
            this.vm.state.isVip = !this.vm.state.isVip;
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_reset, () => {
            this.vm.patch(createDefaultHeroState());
            app.ui.showTips("ViewModel 已重置");
        });
        this.bindNodeClickHandler(NodePaths.ExampleMVVMScenePrefab.btn_lang, this.onToggleLang);
    }

    private async onToggleLang() {
        const nextLang = app.language.lang === "en" ? "zh" : "en";
        await app.language.loadLanguageData("ExampleBundle", nextLang);
        await app.language.changeLang(nextLang);
    }
}
