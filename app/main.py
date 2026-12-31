from __future__ import annotations

import logging
from contextlib import asynccontextmanager

from pathlib import Path

from fastapi import FastAPI, HTTPException
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

from app.agents.market_researcher import MarketResearcher
from app.agents.workflows import WorkflowRunner
from app.api.routes import router
from app.core.config import Settings, get_settings
from app.db.session import Database
from app.llm.factory import ModelFactory
from app.repositories.repository import Repository
from app.services.documents import DocumentService
from app.services.exporter import ArtifactExporter
from app.services.knowledge_base import KnowledgeBaseService
from app.services.task_manager import TaskManager
from app.services.web_search import WebSearchService


def create_app(settings: Settings | None = None) -> FastAPI:
    app_settings = settings or get_settings()

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        app_settings.prepare_directories()
        database = Database(app_settings.database_url)
        database.initialize()
        repository = Repository(database)
        model_factory = ModelFactory(app_settings)
        search_service = WebSearchService(app_settings)
        researcher = MarketResearcher(app_settings, model_factory, search_service)
        document_service = DocumentService(app_settings, repository)
        knowledge_service = KnowledgeBaseService(app_settings, repository, document_service)
        workflows = WorkflowRunner(repository, model_factory, researcher, knowledge_service)
        task_manager = TaskManager(
            repository, workflows, ArtifactExporter(app_settings.artifact_dir, repository)
        )
        app.state.settings = app_settings
        app.state.database = database
        app.state.repository = repository
        app.state.document_service = document_service
        app.state.knowledge_service = knowledge_service
        app.state.task_manager = task_manager
        await task_manager.start()
        try:
            yield
        finally:
            await task_manager.stop()
            database.dispose()

    logging.basicConfig(
        level=getattr(logging, app_settings.log_level.upper(), logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    application = FastAPI(title=app_settings.app_name, version="0.1.0", lifespan=lifespan)
    application.include_router(router)
    _mount_frontend(application)
    return application


def _mount_frontend(application: FastAPI) -> None:
    """Serve the built Vue SPA from the same process so one port covers the site.

    Without ``frontend/frontend/dist`` the app stays API-only, and unknown
    ``/api`` paths keep returning 404 instead of falling back to index.html.
    """
    dist_dir = Path(__file__).resolve().parents[1] / "frontend" / "frontend" / "dist"
    index_file = dist_dir / "index.html"
    if not index_file.is_file():
        return
    if (dist_dir / "assets").is_dir():
        application.mount("/assets", StaticFiles(directory=dist_dir / "assets"), name="assets")

    @application.get("/{full_path:path}", include_in_schema=False)
    def spa_fallback(full_path: str):
        if full_path.startswith("api/"):
            raise HTTPException(status_code=404)
        candidate = (dist_dir / full_path).resolve()
        if full_path and candidate.is_file() and candidate.is_relative_to(dist_dir.resolve()):
            return FileResponse(candidate)
        return FileResponse(index_file)


app = create_app()
