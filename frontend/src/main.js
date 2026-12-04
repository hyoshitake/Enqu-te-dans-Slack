import { createApp, h, onMounted, ref } from 'vue';

createApp({
  setup() {
    const hash = ref('');
    const error = ref('');
    const isLoading = ref(true);

    onMounted(async () => {
      try {
        const response = await fetch('/api/hash');
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        const result = await response.json();
        hash.value = result.hash;
      } catch (cause) {
        console.error('ハッシュの取得に失敗しました', cause);
        error.value = 'ハッシュを取得できませんでした。ページを再読み込みしてください。';
      } finally {
        isLoading.value = false;
      }
    });

    return () => h('main', [
      h('h1', 'サンプル画面'),
      isLoading.value ? h('p', 'ハッシュを取得しています…') : null,
      error.value ? h('p', { role: 'alert' }, error.value) : null,
      hash.value ? h('section', [h('h2', '生成されたハッシュ'), h('code', hash.value)]) : null,
    ]);
  },
}).mount('#app');
