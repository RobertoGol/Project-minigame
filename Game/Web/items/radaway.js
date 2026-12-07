// items/radaway.js
ItemManager.register('radaway', {
    name: 'Антирадин',
    description: 'Выводит радиацию из организма.',
    type: 'consumable',
    use: function() {
        SurvivalManager.removeRads(30); // -30 Радиации
        alert('Вы использовали Антирадин (-30 рад)');
        ItemManager.remove('radaway', 1);
        UI.updateStats();
    }
});