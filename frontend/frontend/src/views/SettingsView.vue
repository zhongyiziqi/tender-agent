<script setup>
import { onMounted, ref } from 'vue'
import { CheckCircle2, Database, KeyRound, Network, ShieldCheck } from '@lucide/vue'
import PageHeader from '../components/PageHeader.vue'
import StatusBadge from '../components/StatusBadge.vue'
import { api } from '../services/api'

const health = ref(null)
const error = ref('')

onMounted(async () => {
  try {
    health.value = await api.health()
  } catch (e) {
    error.value = e.message
  }
})

const items = [
  { icon: Database, title: '知识库管理', desc: '法规政策、产品参数、历史采购案例', state: '待后端接口' },
  { icon: ShieldCheck, title: '规则库管理', desc: '硬规则、软规则与语义规则版本', state: '待后端接口' },
  { icon: KeyRound, title: '用户与权限', desc: '科室、角色、数据范围和审计权限', state: '待后端接口' },
  { icon: Network, title: '模型与部署', desc: '多模型路由、私有化部署与密钥配置', state: '后端环境配置' }
]
</script>

<template>
  <div class="settings-container">
    <PageHeader
      eyebrow="配置中心"
      title="系统管理"
      description="当前版本展示系统连接状态，并预留商业化部署所需的管理能力。"
    />

    <!-- 健康状态卡片 -->
    <section class="panel health-card">
      <div class="health-left">
        <span class="health-icon">
          <CheckCircle2 :size="24" />
        </span>
        <div>
          <small>FastAPI 服务状态</small>
          <h3>{{ health ? '后端服务连接正常' : '正在检测后端服务' }}</h3>
          <p v-if="health">应用：{{ health.app }} · 模型模式：{{ health.llm_mode }}</p>
          <p v-else-if="error" class="form-error">{{ error }}</p>
        </div>
      </div>
      <StatusBadge
        :status="health ? 'completed' : 'pending'"
        :label="health ? '运行正常' : '检测中'"
      />
    </section>

    <!-- 预留模块网格 -->
    <div class="settings-grid">
      <article v-for="item in items" :key="item.title" class="settings-card">
        <span class="card-icon">
          <component :is="item.icon" :size="22" />
        </span>
        <div class="card-content">
          <h3>{{ item.title }}</h3>
          <p>{{ item.desc }}</p>
        </div>
        <em class="card-badge">{{ item.state }}</em>
      </article>
    </div>

    <!-- 底部提示 -->
    <div class="notice-bar commercial">
      <strong>产品化说明</strong>
      <span>当前后端未提供账号、组织、项目持久化、知识库管理、规则管理和人工审核处理接口，因此这些页面仅作为信息架构预留。</span>
    </div>
  </div>
</template>

<style scoped>
/* 仅用最少的代码完成企业级网格布局 */
.settings-container {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

/* 健康状态卡片 */
.health-card {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 24px;
}

.health-left {
  display: flex;
  align-items: center;
  gap: 16px;
}

.health-icon {
  width: 48px;
  height: 48px;
  border-radius: 12px;
  background: #eff6ff;
  color: var(--color-corporate-blue, #1e40af);
  display: grid;
  place-items: center;
}

.health-left small {
  font-size: 13px;
  color: var(--color-slate, #64748b);
}

.health-left h3 {
  font-size: 20px;
  font-weight: 600;
  color: var(--text-main, #0f172a);
  margin: 4px 0;
}

.health-left p {
  font-size: 14px;
  color: var(--color-slate, #64748b);
  margin: 0;
}

/* 模块卡片网格 */
.settings-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 24px;
}

.settings-card {
  background: var(--surface-white, #ffffff);
  border: 1px solid var(--border-light, #e5e7eb);
  border-radius: var(--radius-cards, 12px);
  padding: 24px;
  display: flex;
  align-items: flex-start;
  gap: 16px;
  box-shadow: var(--shadow-sm, 0 1px 2px rgba(15, 23, 42, 0.06));
  position: relative;
}

.card-icon {
  color: var(--color-slate, #64748b);
  margin-top: 2px;
}

.card-content h3 {
  font-size: 16px;
  font-weight: 600;
  color: var(--text-main, #0f172a);
  margin: 0 0 6px;
}

.card-content p {
  font-size: 14px;
  color: var(--color-slate, #64748b);
  margin: 0;
  line-height: 1.5;
  padding-right: 80px; /* 给右上角的 Badge 留出空间 */
}

.card-badge {
  position: absolute;
  right: 24px;
  top: 24px;
  font-style: normal;
  font-size: 12px;
  color: var(--color-slate, #64748b);
  background: var(--color-slate-mist, #f8fafc);
  padding: 4px 10px;
  border-radius: 999px;
  border: 1px solid var(--border-light, #e5e7eb);
}

@media (max-width: 768px) {
  .settings-grid {
    grid-template-columns: 1fr;
  }
}
</style>