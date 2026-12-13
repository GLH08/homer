<template>
  <Generic :item="weatherItem" :badges="badges">
    <template v-if="icon && !serverError" #icon>
      <div class="card-icon" :class="item.background">
        <figure class="image">
          <img
            :src="`https://openweathermap.org/img/wn/${icon}@2x.png`"
            :alt="conditions"
            :title="conditions"
          />
        </figure>
      </div>
    </template>
    <template v-else-if="!serverError && usingFreeApi" #icon>
      <div class="card-icon" :class="item.background">
        <figure class="image">
          <i class="fas fa-cloud-sun" style="font-size: 32px"></i>
        </figure>
      </div>
    </template>
    <template v-if="!serverError && temp !== null" #subtitle>
      <span>{{ temperature }}</span>
      <span v-if="locationTime" class="location-time">{{ locationTime }}</span>
    </template>
  </Generic>
</template>

<script>
import service from "@/mixins/service.js";
import { displayTemperature } from "@/utils/format.js";

const CLOCK_TICK_MS = 15 * 1000;

// card-contract: off fetch -- a third-party public API, which must not receive the proxy or item headers
export default {
  name: "OpenWeather",
  mixins: [service],
  autoUpdate: false,
  data: () => ({
    id: null,
    icon: null,
    name: null,
    temp: null,
    conditions: null,
    timezoneOffset: 0,
    now: Date.now(),
    serverError: null,
    usingFreeApi: false,
  }),
  computed: {
    badges: function () {
      return [this.connectionBadge()];
    },
    weatherItem: function () {
      const item = { ...this.item };
      delete item.background;
      item.name = this.name ?? this.item.name;
      // fork 的点击链接逻辑：配置里的 url 优先；免费接口跳 wttr.in；否则跳 OWM 城市页
      if (this.item.url) {
        item.url = this.item.url;
      } else if (this.usingFreeApi) {
        const location = encodeURIComponent(this.item.location || "Beijing");
        item.url = `https://wttr.in/${location}`;
      } else {
        item.url = this.id ? `https://openweathermap.org/city/${this.id}` : "";
      }
      return item;
    },
    temperature: function () {
      let unit = "K";
      if (this.item.units === "metric") {
        unit = "°C";
      } else if (this.item.units === "imperial") {
        unit = "°F";
      }
      return displayTemperature(this.temp, unit);
    },
    locationTime: function () {
      // wttr.in 不提供时区偏移时不显示时间（fork 行为，避免显示错误时间）
      if (!this.timezoneOffset) return "";
      return this.calcTime(this.timezoneOffset, this.now);
    },
  },
  mounted() {
    this.clock = setInterval(() => {
      this.now = Date.now();
    }, CLOCK_TICK_MS);
  },
  beforeUnmount() {
    clearInterval(this.clock);
  },
  methods: {
    fetchData: function () {
      const apiKey = this.item.apikey || this.item.apiKey;

      // fork 功能：没有 API Key 且未指定 endpoint 时走 wttr.in 免费接口
      if (!apiKey && !this.item.endpoint) {
        return this.fetchFromWttr();
      }

      let locationQuery;

      // Use location ID if specified, otherwise retrieve value from location (name).
      if (this.item.locationId) {
        locationQuery = `id=${this.item.locationId}`;
      } else {
        locationQuery = `q=${this.item.location}`;
      }

      let url = `https://api.openweathermap.org/data/2.5/weather?${locationQuery}&appid=${apiKey}&units=${this.item.units}`;
      if (this.item.endpoint) {
        url = this.item.endpoint;
      }

      this.usingFreeApi = false;
      return this.load(
        fetch(url)
          .then((response) => {
            if (!response.ok) {
              throw new Error(response.statusText);
            }
            return response.json();
          })
          .then((weather) => {
            this.id = weather.id;
            this.name = weather.name;
            this.temp = Number(weather.main.temp);
            this.icon = weather.weather[0].icon;
            this.conditions = weather.weather[0].description;
            this.timezoneOffset = weather.timezone;
          }),
      );
    },
    fetchFromWttr: function () {
      this.usingFreeApi = true;
      const location = this.item.location || "Beijing";
      const url = `https://wttr.in/${encodeURIComponent(location)}?format=j1`;
      return this.load(
        fetch(url)
          .then((response) => {
            if (!response.ok) {
              throw new Error(response.statusText);
            }
            return response.json();
          })
          .then((data) => {
            const current = data.current_condition[0];
            this.temp = Number(current.temp_C);
            this.conditions = current.weatherDesc[0].value;
            this.name =
              data.nearest_area?.[0]?.areaName?.[0]?.value ?? this.item.name;
            this.icon = null;
            this.timezoneOffset = 0;
          }),
      );
    },
    calcTime: (offset, now) => {
      const localTime = new Date(now);
      const utcTime =
        localTime.getTime() + localTime.getTimezoneOffset() * 60000;
      const calculatedTime = new Date(utcTime + 1000 * offset);
      return calculatedTime.toLocaleString([], {
        hour: "2-digit",
        minute: "2-digit",
      });
    },
  },
};
</script>

<style scoped lang="scss">
// Add a border around the weather image.
// Otherwise the image is not always distinguishable.
.card-icon {
  &.circle,
  &.square {
    background-color: #e4e4e4;
  }

  &.circle {
    border-radius: 90%;
  }
}

.dark .card-icon {
  &.circle,
  &.square {
    background-color: #909090;
  }
}

//Location Time
.location-time {
  margin-left: 20px;
}
</style>
