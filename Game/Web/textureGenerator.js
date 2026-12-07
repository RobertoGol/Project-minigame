// textureGenerator.js - Процедурная генерация текстур (Log Horizon Style)
const TextureGenerator = {
    // Генерация травы
    createGrassTexture: function() {
        const canvas = document.createElement('canvas');
        canvas.width = 256;
        canvas.height = 256;
        const ctx = canvas.getContext('2d');

        // Базовый зеленый цвет (как на скриншотах Log Horizon)
        ctx.fillStyle = '#4caf50';
        ctx.fillRect(0, 0, 256, 256);

        // Добавляем "шум" - травинки
        for (let i = 0; i < 5000; i++) {
            ctx.fillStyle = Math.random() > 0.5 ? '#66bb6a' : '#388e3c';
            const x = Math.random() * 256;
            const y = Math.random() * 256;
            ctx.fillRect(x, y, 2, 2);
        }

        // Добавляем маленькие цветочки (как на картинке с домом)
        for (let i = 0; i < 50; i++) {
            ctx.fillStyle = Math.random() > 0.5 ? '#ffeb3b' : '#e91e63'; // Желтые и розовые
            const x = Math.random() * 256;
            const y = Math.random() * 256;
            ctx.beginPath();
            ctx.arc(x, y, 2, 0, Math.PI * 2);
            ctx.fill();
        }

        const texture = new THREE.CanvasTexture(canvas);
        texture.wrapS = THREE.RepeatWrapping;
        texture.wrapT = THREE.RepeatWrapping;
        texture.repeat.set(10, 10); // Тайлинг (повторение)
        return texture;
    },

    // Генерация текстуры дерева (для гаража и верстака)
    createWoodTexture: function() {
        const canvas = document.createElement('canvas');
        canvas.width = 128;
        canvas.height = 128;
        const ctx = canvas.getContext('2d');

        ctx.fillStyle = '#5d4037'; // Темно-коричневый
        ctx.fillRect(0, 0, 128, 128);

        // Рисуем доски
        ctx.strokeStyle = '#3e2723';
        ctx.lineWidth = 2;
        for (let i = 0; i < 128; i += 16) {
            ctx.beginPath();
            ctx.moveTo(0, i);
            ctx.lineTo(128, i);
            ctx.stroke();
        }
        
        const texture = new THREE.CanvasTexture(canvas);
        texture.wrapS = THREE.RepeatWrapping;
        texture.wrapT = THREE.RepeatWrapping;
        return texture;
    }
};