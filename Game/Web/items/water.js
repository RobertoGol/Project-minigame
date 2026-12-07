// items/water.js
ItemManager.register('dirty_water', {
    name: 'Грязная вода',
    description: 'Восстанавливает жажду, но добавляет радиацию.',
    type: 'consumable',
    use: function() {
        SurvivalManager.consume('water', 30);
        SurvivalManager.addRads(5); // +5 Радиации
        alert('Вы выпили грязной воды (+30 к жажде, +5 рад)');
        ItemManager.remove('dirty_water', 1);
        UI.updateStats();
    }
});