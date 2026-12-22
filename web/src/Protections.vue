<!-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0 -->
<script setup>
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { nui } from './nui'
const list = ref({})
const query = ref('')
const rows = computed(() => Object.entries(list.value)
  .filter(([key]) => key.toLowerCase().includes(query.value.toLowerCase()))
  .sort(([a], [b]) => a.localeCompare(b)))
const on = e => { if (e.data.action === 'protections') list.value = e.data.list }
onMounted(() => { window.addEventListener('message', on); nui('getProtections') })
onUnmounted(() => window.removeEventListener('message', on))
const label = key => key.replace('Shield', '').replace(/([a-z])([A-Z])/g, '$1 $2')
</script>
<template>
  <input v-model="query" placeholder="Search protections" />
  <div class="grid">
    <button v-for="[key, value] in rows" :key="key" class="toggle" :class="{ on: value }" :aria-pressed="value"
      @click="nui('setProtection', { key, value: !value })">
      <span>{{ label(key) }}</span><b>{{ value ? 'On' : 'Off' }}</b>
    </button>
  </div>
</template>
