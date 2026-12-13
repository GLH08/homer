<template>
  <Generic
    :item="item"
    :title="error.message"
    :subtitle="$t('error.failedToLoad')"
    class="component-error"
  >
    <template #aside>⚠️</template>
  </Generic>
</template>

<script>
import service from "@/mixins/service.js";

export default {
  name: "Error",
  mixins: [service],
  props: {
    error: Object,
  },
};
</script>
