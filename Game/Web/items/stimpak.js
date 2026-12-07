// items/stimpak.js
ItemManager.register('stimpak', {
    name: 'Стимпак',
    description: 'Восстанавливает 30 HP при использовании.',
    type: 'consumable',
    use: function() {
        GAME_STATE.hp = Math.min(GAME_STATE.maxHp, GAME_STATE.hp + 30);
        alert('Вы использовали Стимпак (+30 HP)');
        UI.updateStats();
    }
});