#ifndef UKFUELSECRETS_H
#define UKFUELSECRETS_H
#include <QObject>
#include <QDebug>
#include <QCryptographicHash>
#include <Secrets/secretmanager.h>
#include <Secrets/storesecretrequest.h>
#include <Secrets/storedsecretrequest.h>
#include <Secrets/deletesecretrequest.h>

class UKFuelSecrets : public QObject {
    Q_OBJECT
public:
    explicit UKFuelSecrets(QObject *parent = nullptr) : QObject(parent) {}
    Q_INVOKABLE void load(const QString &client) {
        if (client.isEmpty()) return;
        using namespace Sailfish::Secrets;
        auto *r = new StoredSecretRequest(this);
        r->setManager(&manager);
        r->setIdentifier(identifier(client));
        r->setUserInteractionMode(SecretManager::PreventInteraction);
        connect(r, &Request::statusChanged, this, [this,r,client]() {
            if (r->status() != Request::Finished) return;
            if (r->result().code() == Result::Succeeded)
                emit loaded(client,QString::fromUtf8(r->secret().data()));
            else {
                qWarning() << "UK Fuel Finder secure load failed: error code" << r->result().errorCode();
                emit unavailable(client);
            }
            r->deleteLater();
        });
        r->startRequest();
    }
    Q_INVOKABLE void save(const QString &client,const QString &value) {
        if (client.isEmpty() || value.isEmpty()) return;
        using namespace Sailfish::Secrets;
        auto *r = new StoreSecretRequest(this);
        Secret s(identifier(client));
        s.setData(value.toUtf8());
        s.setType(Secret::TypeBlob);
        r->setManager(&manager);
        r->setSecretStorageType(StoreSecretRequest::StandaloneDeviceLockSecret);
        r->setDeviceLockUnlockSemantic(SecretManager::DeviceLockKeepUnlocked);
        r->setAccessControlMode(SecretManager::OwnerOnlyMode);
        r->setEncryptionPluginName(SecretManager::DefaultEncryptionPluginName);
        r->setUserInteractionMode(SecretManager::SystemInteraction);
        r->setSecret(s);
        connect(r, &Request::statusChanged, this, [this,r,client]() {
            if (r->status() != Request::Finished) return;
            if (r->result().code() != Result::Succeeded)
                qWarning() << "UK Fuel Finder secure save failed: error code" << r->result().errorCode();
            emit saved(client,r->result().code() == Result::Succeeded);
            r->deleteLater();
        });
        r->startRequest();
    }
    Q_INVOKABLE void forget(const QString &client) {
        if (client.isEmpty()) return;
        using namespace Sailfish::Secrets;
        auto *r = new DeleteSecretRequest(this);
        r->setManager(&manager);
        r->setIdentifier(identifier(client));
        r->setUserInteractionMode(SecretManager::SystemInteraction);
        connect(r, &Request::statusChanged, this, [this,r,client]() {
            if (r->status() != Request::Finished) return;
            emit forgotten(client,r->result().code() == Result::Succeeded);
            r->deleteLater();
        });
        r->startRequest();
    }
signals:
    void loaded(const QString &client,const QString &value);
    void unavailable(const QString &client);
    void saved(const QString &client,bool ok);
    void forgotten(const QString &client,bool ok);
private:
    Sailfish::Secrets::SecretManager manager;
    static Sailfish::Secrets::Secret::Identifier identifier(const QString &client) {
        return Sailfish::Secrets::Secret::Identifier(
            QStringLiteral("harbour-spritradar.uk.") + QString::fromLatin1(QCryptographicHash::hash(client.toUtf8(),QCryptographicHash::Sha256).toHex()),
            QString(),Sailfish::Secrets::SecretManager::DefaultEncryptedStoragePluginName);
    }
};
#endif
