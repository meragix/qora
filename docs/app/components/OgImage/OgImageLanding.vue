<script lang="ts" setup>
// Replaces the Docus landing card, which shows the site name in small text
// with no mark: a shared link should carry the Qora logo and accent.
import { computed } from 'vue'
// Inlined: the OG renderer does not fetch files from public/. Sized like the
// header logo: the mark is as tall as the name's font size (48px).
import mark from '../../../public/logo/qora-mark.png?inline'

const props = withDefaults(defineProps<{ title?: string, description?: string }>(), {
  title: 'title',
  description: 'description',
})

const title = computed(() => (props.title || '').slice(0, 80))
const description = computed(() => {
  const text = props.description || ''
  return text.length > 260 ? `${text.slice(0, 259)}…` : text
})
</script>

<template>
  <div class="w-full h-full flex flex-col justify-center bg-zinc-900 px-20">
    <div class="flex items-center mb-12">
      <img
        :src="mark"
        :style="{ width: '48px', height: '48px' }"
      >
      <span class="ml-5 text-5xl font-semibold text-white">Qora</span>
    </div>
    <h1 class="m-0 mb-6 text-6xl font-semibold leading-tight text-white">
      {{ title }}
    </h1>
    <p class="m-0 text-3xl leading-snug text-zinc-400">
      {{ description }}
    </p>
    <div class="absolute bottom-0 left-0 w-full h-3 bg-purple-500" />
  </div>
</template>
