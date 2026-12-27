// 仅测试服务器注入此脚本。触发预制体绑定的真实触摸回调。
async function checkGame() {
    const cc = await System.import('cc');
    const delay = ms => new Promise(resolve => setTimeout(resolve, ms));
    const find = (name, parent = cc.director.getScene()) => {
        if (!parent) return;
        if (parent.name === name) return parent;
        for (const child of parent.children) {
            const node = find(name, child);
            if (node) return node;
        }
    };
    async function until(description, test) {
        for (let i = 0; i < 120; i++) {
            if (test()) return;
            await delay(80);
        }
        throw new Error('等待超时 ' + description);
    }
    async function press(key) {
        await until(key, () => find(key)?.activeInHierarchy);
        find(key).emit(cc.Node.EventType.TOUCH_END);
        await delay(100);
    }
    await press('btn_start');
    await until('示例列表', () => find('list')?.children.length === 3);
    await press('btn_create');
    await press('btn_confirm');
    await until('弹窗新增', () => find('list').children.length === 4 && !find('btn_confirm'));
    await press('btn_mvvm_scene');
    await press('btn_add_gold');
    await press('btn_damage');
    await press('btn_damage');
    await press('btn_vip');
    const card = () => find('lbl_hero_card').getComponent(cc.Label).string;
    await until('数据联动', () => card().includes('600') && find('low_hp_warn').active && find('vip_badge').active);
    const initial = card();
    await press('btn_lang');
    await until('语言切换', () => card() !== initial && card().includes('600'));
    await press('btn_back');
    await press('btn_sub_scene');
    await press('btn_remote_5s');
    await press('btn_home');
    await delay(5500);
    await until('过期挂载', () => find('btn_start') && !find('preview_slot'));
}

const report = message => fetch('/__result', { method: 'POST', body: message });
window.addEventListener('error', event => report(event.error?.stack || event.message));
window.addEventListener('unhandledrejection', event => report(event.reason?.stack || String(event.reason)));
checkGame().then(() => report('CCF_COCOS_OK'), error => report(error.stack || String(error)));
