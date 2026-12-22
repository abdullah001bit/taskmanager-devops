from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db import get_session
from app.models import Task, TaskStatus
from app.schemas import TaskCreate, TaskRead, TaskUpdate

router = APIRouter(prefix="/api/tasks", tags=["tasks"])
DbSession = Annotated[Session, Depends(get_session)]


def find_task(task_id: int, session: DbSession) -> Task:
    task = session.get(Task, task_id)
    if task is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Task not found")
    return task


FoundTask = Annotated[Task, Depends(find_task)]


@router.get("", response_model=list[TaskRead])
def list_tasks(
    session: DbSession,
    status: TaskStatus | None = None,
    limit: Annotated[int, Query(ge=1, le=200)] = 100,
    offset: Annotated[int, Query(ge=0)] = 0,
):
    query = select(Task).order_by(Task.id.desc()).limit(limit).offset(offset)
    if status is not None:
        query = query.where(Task.status == status)
    return session.scalars(query).all()


@router.post("", response_model=TaskRead, status_code=status.HTTP_201_CREATED)
def create_task(payload: TaskCreate, session: DbSession):
    task = Task(**payload.model_dump())
    session.add(task)
    session.commit()
    return task


@router.get("/{task_id}", response_model=TaskRead)
def get_task(task: FoundTask):
    return task


@router.patch("/{task_id}", response_model=TaskRead)
def update_task(payload: TaskUpdate, task: FoundTask, session: DbSession):
    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(task, field, value)
    session.commit()
    session.refresh(task)
    return task


@router.delete("/{task_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_task(task: FoundTask, session: DbSession):
    session.delete(task)
    session.commit()
